import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';
import '../models/user_model.dart';
import '../services/storage_service.dart';
import '../services/device_binding_service.dart';
import '../services/api_service.dart';
import '../services/mongodb_service.dart';

class AuthProvider with ChangeNotifier {
  UserModel? _currentUser;
  bool _isLoading = false;
  bool _isInitialized = false;
  String? _loginError;

  UserModel? get currentUser => _currentUser;
  bool get isLoading => _isLoading;
  bool get isInitialized => _isInitialized;
  bool get isLoggedIn => _currentUser != null;
  String? get loginError => _loginError;

  AuthProvider() {
    _initSession();
  }

  Future<void> _initSession() async {
    _isLoading = true;
    notifyListeners();

    try {
      // Restore locally cached session first for fast startup
      final savedUser = await StorageService.getUser();
      final isLoggedIn = await StorageService.isLoggedIn();
      if (savedUser != null && isLoggedIn) {
        _currentUser = savedUser;
        debugPrint('[AuthProvider] Restored session from SharedPreferences for: ${_currentUser?.name} (${_currentUser?.rollNumber ?? _currentUser?.id})');
      } else {
        debugPrint('[AuthProvider] No active session found in SharedPreferences.');
      }
    } catch (e) {
      debugPrint('[AuthProvider] Error in _initSession: $e');
    }

    _isLoading = false;
    _isInitialized = true;
    notifyListeners();

    if (_currentUser != null) {
      // Sync latest profile fields (e.g. year, division, department) from MongoDB
      refreshCurrentUser();
    }
  }

  /// Re-fetches the logged-in user's document from MongoDB and updates cached state.
  Future<UserModel?> refreshCurrentUser() async {
    final user = _currentUser;
    if (user == null) return null;

    try {
      Map<String, dynamic>? doc;
      if (user.isStudent) {
        final candidates = [
          user.id,
          if (user.studentId != null) user.studentId!,
          if (user.rollNumber != null) user.rollNumber!,
          user.email,
        ].where((e) => e.trim().isNotEmpty).toList();

        for (final id in candidates) {
          doc = await MongoDbService.getStudentDocByIdentifier(id);
          if (doc != null) break;
        }
        if (doc != null) {
          final fresh = MongoDbService.studentDocToUserModel(doc);
          _currentUser = fresh;
          await StorageService.saveUser(fresh);
          notifyListeners();
          return fresh;
        }
      } else {
        final candidates = [
          if (user.facultyId != null) user.facultyId!,
          user.id,
          user.email,
        ].where((e) => e.trim().isNotEmpty).toList();

        for (final id in candidates) {
          doc = await MongoDbService.getFacultyDocByIdentifier(id);
          if (doc != null) break;
        }
        if (doc != null) {
          final fresh = MongoDbService.facultyDocToUserModel(doc);
          _currentUser = fresh;
          await StorageService.saveUser(fresh);
          notifyListeners();
          return fresh;
        }
      }
    } catch (e) {
      debugPrint('[AuthProvider] refreshCurrentUser error: $e');
    }
    return _currentUser;
  }

  /// Sets current user session directly (e.g. from splash screen auto-login or registration)
  void setCurrentUser(UserModel user) {
    _currentUser = user;
    _isInitialized = true;
    _isLoading = false;
    notifyListeners();
    debugPrint('[AuthProvider] Set current user session: ${user.name} (${user.rollNumber ?? user.id})');
  }

  // ─────────────────────────────────────────────
  // STUDENT LOGIN — Direct Database Authentication (MongoDB)
  // ─────────────────────────────────────────────

  static final RegExp _emailRegex = RegExp(
    r'^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}$',
  );

  Future<bool> loginStudent({
    required String email,
    required String password,
  }) async {
    _isLoading = true;
    _loginError = null;
    notifyListeners();

    try {
      final trimmedEmail = email.trim();
      final trimmedPassword = password.trim();

      if (trimmedEmail.isEmpty || trimmedPassword.isEmpty) {
        _loginError = 'Please enter both your Email ID and Password.';
        _isLoading = false;
        notifyListeners();
        return false;
      }

      if (!_emailRegex.hasMatch(trimmedEmail)) {
        _loginError = 'Please enter a valid Email ID (e.g. student@college.edu).';
        _isLoading = false;
        notifyListeners();
        return false;
      }

      // 1. Direct MongoDB Query by Email ID — Does not include n8n
      final doc = await MongoDbService.getStudentDocByEmail(trimmedEmail);

      if (doc == null) {
        if (!MongoDbService.isConnected) {
          _loginError = 'Unable to connect to the database. Please check your internet connection.';
        } else {
          _loginError = 'No student account found for "$trimmedEmail". Please check your email ID.';
        }
        _isLoading = false;
        notifyListeners();
        return false;
      }

      // 2. Validate Password against database credentials
      final dbPassword = (doc['Password'] ?? doc['password'] ?? doc['pass'] ?? doc['studentPassword'])?.toString();
      if (dbPassword != null && dbPassword.isNotEmpty) {
        if (dbPassword.trim() != trimmedPassword) {
          _loginError = 'Incorrect password entered. Please try again.';
          _isLoading = false;
          notifyListeners();
          return false;
        }
      }

      // 3. Device Binding Validation
      final deviceId = await DeviceBindingService.getDeviceId();
      final boundDeviceId = (doc['deviceId'] ?? doc['boundDeviceId'])?.toString();
      final isDeviceBound = doc['isDeviceBound'] == true || (boundDeviceId != null && boundDeviceId.isNotEmpty);

      if (isDeviceBound && boundDeviceId != null && boundDeviceId.isNotEmpty && boundDeviceId != deviceId) {
        _loginError = 'This student account is bound to another device. Please contact administration to reset your device binding.';
        _isLoading = false;
        notifyListeners();
        return false;
      }

      // 4. Update Device Binding in MongoDB if not already bound
      final studentIdKey = (doc['rollNumber'] ?? doc['roll_no'] ?? doc['studentId'] ?? doc['_id'] ?? trimmedEmail).toString();
      if (!isDeviceBound || boundDeviceId == null || boundDeviceId.isEmpty) {
        await MongoDbService.updateStudentDevice(studentIdKey, deviceId);
      }

      // 5. Construct local UserModel session
      var dbUser = MongoDbService.studentDocToUserModel(doc);

      dbUser = UserModel(
        id: dbUser.id,
        name: dbUser.name,
        email: dbUser.email,
        mobile: dbUser.mobile,
        role: UserRole.student,
        rollNumber: dbUser.rollNumber,
        course: dbUser.course,
        year: dbUser.year,
        division: dbUser.division,
        studentClass: dbUser.studentClass,
        department: dbUser.department,
        studentId: dbUser.studentId,
        faceImageUrls: dbUser.faceImageUrls,
        isFaceRegistered: dbUser.isFaceRegistered,
        isDeviceBound: true,
        boundDeviceId: deviceId,
        isActive: dbUser.isActive,
      );

      _currentUser = dbUser;
      await StorageService.saveUser(dbUser);
      _isLoading = false;
      notifyListeners();
      return true;
    } catch (e) {
      debugPrint('[AuthProvider] loginStudent error: $e');
      _loginError = 'Authentication error: ${e.toString().replaceAll("Exception: ", "")}';
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }

  // ─────────────────────────────────────────────
  // FACULTY LOGIN
  // ─────────────────────────────────────────────

  Future<bool> loginFaculty({
    required String email,
    required String password,
  }) async {
    _isLoading = true;
    _loginError = null;
    notifyListeners();

    try {
      final trimmedEmail = email.trim();
      final trimmedPassword = password.trim();

      if (trimmedEmail.isEmpty || trimmedPassword.isEmpty) {
        _loginError = 'Please enter both your Email ID and Password.';
        _isLoading = false;
        notifyListeners();
        return false;
      }

      if (!_emailRegex.hasMatch(trimmedEmail)) {
        _loginError = 'Please enter a valid Email ID (e.g. prof@college.edu).';
        _isLoading = false;
        notifyListeners();
        return false;
      }

      // 1. Direct MongoDB Query by Email ID
      final doc = await MongoDbService.getFacultyDocByEmail(trimmedEmail);

      if (doc == null) {
        if (!MongoDbService.isConnected) {
          _loginError = 'Unable to connect to database. Please check your internet connection.';
        } else {
          _loginError = 'No faculty account found for "$trimmedEmail". Please check your email ID.';
        }
        _isLoading = false;
        notifyListeners();
        return false;
      }

      // 2. Validate Password
      final dbPassword = (doc['Password'] ?? doc['password'] ?? doc['pass'] ?? doc['facultyPassword'])?.toString();
      if (dbPassword != null && dbPassword.isNotEmpty) {
        if (dbPassword.trim() != trimmedPassword) {
          _loginError = 'Incorrect password entered. Please try again.';
          _isLoading = false;
          notifyListeners();
          return false;
        }
      }

      // 3. Construct local UserModel session from database
      final facUser = MongoDbService.facultyDocToUserModel(doc);

      _currentUser = facUser;
      await StorageService.saveUser(facUser);
      _isLoading = false;
      notifyListeners();
      return true;
    } catch (e) {
      debugPrint('[AuthProvider] loginFaculty error: $e');
      _loginError = 'Faculty authentication error: ${e.toString().replaceAll("Exception: ", "")}';
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }

  // ─────────────────────────────────────────────
  // STUDENT REGISTRATION — InsightFace & n8n
  // ─────────────────────────────────────────────

  Future<Map<String, dynamic>> registerStudentComplete({
    required String name,
    required String rollNumber,
    required String email,
    required String mobile,
    required String course,
    required String year,
    required String division,
    required String department,
    String? password,
    List<File>? imageFiles,
    List<String>? faceBase64Images,
    String? supabaseAccessToken,
  }) async {
    _isLoading = true;
    notifyListeners();

    final deviceId = await DeviceBindingService.getDeviceId();

    final studentDetails = {
      'name': name,
      'rollNumber': rollNumber,
      'roll_no': rollNumber,
      'email': email,
      'mobile': mobile,
      'course': course,
      'year': year,
      'division': division,
      'department': department,
    };

    // Send face images to n8n webhook for InsightFace registration
    final apiResult = await ApiService.registerStudent(
      studentDetails: studentDetails,
      imageFiles: imageFiles ?? [],
      faceBase64Images: faceBase64Images,
      deviceId: deviceId,
      supabaseAccessToken: supabaseAccessToken,
    );

    final isSuccess = apiResult['success'] == true;

    if (isSuccess) {
      final nextStudentId = "STU-$rollNumber";
      final newUser = UserModel(
        id: nextStudentId,
        name: name,
        email: email,
        mobile: mobile,
        role: UserRole.student,
        rollNumber: rollNumber,
        course: course,
        year: year,
        division: division,
        studentClass: "$year-$division",
        department: department,
        studentId: rollNumber,
        isFaceRegistered: true,
        isDeviceBound: true,
        boundDeviceId: deviceId,
      );

      // Save student record to MongoDB students collection ONLY on webhook/AI success
      await MongoDbService.insertStudent(
        newUser,
        password: (password != null && password.trim().isNotEmpty)
            ? password.trim()
            : name.trim().split(RegExp(r'\s+')).first,
      );

      _currentUser = newUser;
      await StorageService.saveUser(newUser);
      _isLoading = false;
      notifyListeners();
      return {
        'success': true,
        'statusCode': 200,
        'message': apiResult['message'] ?? 'Student Registered Successfully',
      };
    }

    _isLoading = false;
    notifyListeners();
    return {
      'success': false,
      'statusCode': apiResult['statusCode'] ?? 400,
      'message': apiResult['message'] ?? 'Registration failed. Please check internet connection or n8n server.',
    };
  }

  // ─────────────────────────────────────────────
  // FACULTY REGISTRATION
  // ─────────────────────────────────────────────

  Future<bool> registerFaculty({
    required String name,
    required String facultyId,
    required String email,
    required String mobile,
    required String department,
    required String designation,
    required List<String> subjects,
    String? password,
  }) async {
    _isLoading = true;
    notifyListeners();

    final newUser = UserModel(
      id: facultyId.isNotEmpty ? facultyId : "FAC-${const Uuid().v4().substring(0, 6)}",
      name: name,
      email: email,
      mobile: mobile,
      role: UserRole.faculty,
      facultyId: facultyId,
      department: department,
      designation: designation,
      subjectsHandled: subjects,
    );

    // Save directly to MongoDB faculty collection
    await MongoDbService.insertFaculty(newUser, password: password ?? "faculty123");

    _currentUser = newUser;
    await StorageService.saveUser(newUser);

    _isLoading = false;
    notifyListeners();
    return true;
  }

  // ─────────────────────────────────────────────
  // DEVICE & SESSION
  // ─────────────────────────────────────────────

  Future<void> unbindCurrentDevice() async {
    await DeviceBindingService.unbindDevice();
    if (_currentUser != null) {
      _currentUser = UserModel(
        id: _currentUser!.id,
        name: _currentUser!.name,
        email: _currentUser!.email,
        mobile: _currentUser!.mobile,
        role: _currentUser!.role,
        rollNumber: _currentUser!.rollNumber,
        course: _currentUser!.course,
        year: _currentUser!.year,
        division: _currentUser!.division,
        studentClass: _currentUser!.studentClass,
        department: _currentUser!.department,
        isFaceRegistered: _currentUser!.isFaceRegistered,
        isDeviceBound: false,
        boundDeviceId: null,
      );
      await StorageService.saveUser(_currentUser!);
      notifyListeners();
    }
  }

  Future<void> logout() async {
    await StorageService.clearSession();
    _currentUser = null;
    notifyListeners();
  }
}
