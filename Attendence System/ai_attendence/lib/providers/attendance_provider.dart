import 'dart:io';
import 'package:flutter/foundation.dart';
import '../models/session_model.dart';
import '../models/attendance_record.dart';
import '../models/user_model.dart';
import '../models/subject_model.dart';
import '../models/subject_attendance_model.dart';
import '../services/location_service.dart';
import '../services/device_binding_service.dart';
import '../services/api_service.dart';
import '../services/mongodb_service.dart';
import '../config/app_config.dart';
import '../config/date_time_utils.dart';

class AttendanceProvider with ChangeNotifier {
  final List<AttendanceSessionModel> _sessions = [];
  final List<AttendanceRecordModel> _studentRecords = [];
  List<SubjectModel> _subjectModels = [];
  Map<String, String> _subjectNameMap = {};
  bool _isLoading = false;
  bool _isDbLoaded = false;
  String? _errorMessage;
  List<String> _subjects = [];

  List<AttendanceSessionModel> get sessions => _sessions;
  List<AttendanceRecordModel> get studentRecords => _studentRecords;
  List<SubjectModel> get subjectModels => _subjectModels;
  Map<String, String> get subjectNameMap => _subjectNameMap;
  List<String> get availableSubjects => _subjects;
  List<String> get subjects => _subjects;
  bool get isLoading => _isLoading;
  bool get isDbLoaded => _isDbLoaded;
  String? get errorMessage => _errorMessage;

  AttendanceProvider();

  // ─────────────────────────────────────────────
  // ATTENDANCE STATISTICS CALCULATION (Rule #11)
  // ─────────────────────────────────────────────

  /// Total applicable conducted sessions (where endTime <= now or marked)
  int get totalConductedClasses {
    final conductedSessionIds = <String>{};
    final now = DateTimeUtils.nowIst();

    for (final s in _sessions) {
      if (s.endTime.isBefore(now) ||
          s.calculatedStatus == SessionStatus.expired ||
          s.calculatedStatus == SessionStatus.closed) {
        conductedSessionIds.add(s.sessionId);
      }
    }

    // Also include any sessions from attendance records that might have already finished
    for (final r in _studentRecords) {
      if (r.sessionId.isNotEmpty) {
        conductedSessionIds.add(r.sessionId);
      }
    }

    return conductedSessionIds.length;
  }

  /// Number of unique conducted sessions where student was marked Present
  int get presentCount {
    final presentSessions = <String>{};
    for (final r in _studentRecords) {
      if (r.status.toLowerCase() == 'present' && r.sessionId.isNotEmpty) {
        presentSessions.add(r.sessionId);
      }
    }
    return presentSessions.length;
  }

  /// Absent count: conducted sessions where no Present record exists
  int get absentCount {
    final total = totalConductedClasses;
    final present = presentCount;
    return total >= present ? total - present : 0;
  }

  /// Overall attendance percentage = (presentSessions / totalApplicableSessions) * 100
  double get overallAttendancePercentage {
    final total = totalConductedClasses;
    if (total == 0) {
      // If no sessions conducted yet, check if student has any records
      return _studentRecords.isNotEmpty ? 100.0 : 0.0;
    }
    final pct = (presentCount / total) * 100.0;
    return pct > 100.0 ? 100.0 : pct;
  }

  /// Attendance status label and color state
  String get overallStatusLabel {
    final pct = overallAttendancePercentage;
    if (pct >= 85.0) return "Good Attendance";
    if (pct >= 75.0) return "Warning";
    return "Low Attendance";
  }

  /// Subject-wise dynamic attendance models
  List<SubjectAttendanceModel> get subjectAttendanceList {
    final Map<String, List<AttendanceRecordModel>> recordsBySubject = {};
    final Map<String, int> conductedBySubject = {};
    final now = DateTimeUtils.nowIst();

    // Map sessions to subjects
    for (final s in _sessions) {
      final subKey = s.subject.trim();
      if (subKey.isNotEmpty &&
          (s.endTime.isBefore(now) ||
              s.calculatedStatus != SessionStatus.upcoming)) {
        conductedBySubject[subKey] = (conductedBySubject[subKey] ?? 0) + 1;
      }
    }

    // Map records to subjects
    for (final r in _studentRecords) {
      final subKey = r.subject.trim();
      if (subKey.isNotEmpty) {
        recordsBySubject.putIfAbsent(subKey, () => []).add(r);
        if (!conductedBySubject.containsKey(subKey)) {
          conductedBySubject[subKey] = 1;
        }
      }
    }

    // Also include enrolled subjects from subjectModels if available
    for (final sm in _subjectModels) {
      final name = sm.subjectName.trim();
      if (name.isNotEmpty &&
          !recordsBySubject.containsKey(name) &&
          !conductedBySubject.containsKey(name)) {
        conductedBySubject[name] = 0;
      }
    }

    final List<SubjectAttendanceModel> result = [];
    final allSubjectNames = {
      ...conductedBySubject.keys,
      ...recordsBySubject.keys
    };

    for (final subName in allSubjectNames) {
      final recs = recordsBySubject[subName] ?? [];
      final present = recs
          .where((r) => r.status.toLowerCase() == 'present')
          .map((r) => r.sessionId)
          .toSet()
          .length;
      final conducted = conductedBySubject[subName] ?? recs.length;
      final total = conducted >= present ? conducted : present;
      final pct = total > 0 ? (present / total) * 100.0 : 0.0;

      // Find code if possible
      String code = "";
      for (final sm in _subjectModels) {
        if (sm.subjectName.toLowerCase() == subName.toLowerCase()) {
          code = sm.subjectCode;
          break;
        }
      }

      result.add(
        SubjectAttendanceModel(
          subjectId: subName,
          subjectName: subName,
          subjectCode: code.isNotEmpty
              ? code
              : subName
                  .substring(0, subName.length > 3 ? 3 : subName.length)
                  .toUpperCase(),
          present: present,
          absent: total >= present ? total - present : 0,
          total: total,
          attendancePercentage: pct,
        ),
      );
    }

    return result;
  }

  /// Complete, accurate attendance history combining conducted sessions and marked records
  /// so both Present and Absent entries appear in chronological order (newest first).
  List<AttendanceRecordModel> get studentHistoryRecords {
    final now = DateTimeUtils.nowIst();
    final Map<String, AttendanceRecordModel> recordBySessionId = {};

    for (final r in _studentRecords) {
      if (r.sessionId.isEmpty) continue;
      final existing = recordBySessionId[r.sessionId];
      if (existing == null ||
          (existing.status.toLowerCase() != 'present' &&
              r.status.toLowerCase() == 'present')) {
        recordBySessionId[r.sessionId] = r;
      }
    }

    final List<AttendanceRecordModel> history = [];
    final Set<String> seenSessionIds = {};

    for (final s in _sessions) {
      final hasRecord = recordBySessionId.containsKey(s.sessionId);
      final isConducted = s.endTime.isBefore(now) ||
          s.calculatedStatus == SessionStatus.expired ||
          s.calculatedStatus == SessionStatus.closed;

      if (isConducted || hasRecord) {
        if (s.sessionId.isNotEmpty) {
          seenSessionIds.add(s.sessionId);
        }
        if (hasRecord) {
          history.add(recordBySessionId[s.sessionId]!);
        } else {
          history.add(
            AttendanceRecordModel(
              recordId: 'absent_${s.sessionId}',
              sessionId: s.sessionId,
              studentId: '',
              studentName: '',
              rollNumber: '',
              subject: s.subject,
              subjectId: s.subjectId,
              room: s.room,
              timestamp: s.startTime,
              status: 'Absent',
              confidenceScore: 0.0,
              distanceMeters: 0.0,
              locationVerified: false,
              deviceVerified: false,
            ),
          );
        }
      }
    }

    // Include any marked records whose session was outside the fetched session list
    for (final r in _studentRecords) {
      if (r.sessionId.isEmpty || !seenSessionIds.contains(r.sessionId)) {
        history.add(r);
      }
    }

    history.sort((a, b) => b.timestamp.compareTo(a.timestamp));
    return history;
  }

  String _resolveSubjectName(String subject, String subjectId) {
    final key1 = subject.trim();
    final key2 = subjectId.trim();
    final resolved = _subjectNameMap[key1] ??
        _subjectNameMap[key1.toLowerCase()] ??
        _subjectNameMap[key1.toUpperCase()] ??
        _subjectNameMap[key2] ??
        _subjectNameMap[key2.toLowerCase()] ??
        _subjectNameMap[key2.toUpperCase()];
    if (resolved != null && resolved.isNotEmpty) {
      return resolved;
    }
    return key1.isNotEmpty ? key1 : key2;
  }

  // ─────────────────────────────────────────────
  // LOAD DYNAMIC STUDENT DATA DIRECTLY FROM MONGODB
  // ─────────────────────────────────────────────

  Future<void> loadAllStudentData(UserModel student) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      // 1. Fetch Subjects and complete subject map directly from MongoDB
      final subMapFuture = MongoDbService.getSubjectMap();
      var subjects = await MongoDbService.getSubjects(
        year: student.year,
        department: student.department ?? student.course,
      );
      if (subjects.isEmpty) {
        subjects = await MongoDbService.getSubjects();
      }
      final globalSubMap = await subMapFuture;

      _subjectModels = subjects;
      _subjects = subjects.map((s) => s.subjectName).toList();
      _subjectNameMap = {
        ...globalSubMap,
        for (var s in subjects) s.subjectId: s.subjectName,
        for (var s in subjects) s.subjectId.toLowerCase(): s.subjectName,
        for (var s in subjects) s.id: s.subjectName,
        for (var s in subjects) s.id.toLowerCase(): s.subjectName,
        if (subjects.isNotEmpty)
          for (var s in subjects)
            if (s.subjectCode.isNotEmpty) s.subjectCode: s.subjectName,
      };

      // 2. Fetch Sessions directly from MongoDB for this student's class
      final sessions = await MongoDbService.getSessionsForStudentClass(
        year: student.year ?? '',
        division: student.division ?? '',
        department: student.department ?? student.course,
      );

      final resolvedSessions = sessions.map((s) {
        final resolvedName = _resolveSubjectName(s.subject, s.subjectId);
        return AttendanceSessionModel(
          sessionId: s.sessionId,
          facultyId: s.facultyId,
          facultyName: s.facultyName,
          subject: resolvedName.isNotEmpty ? resolvedName : s.subject,
          subjectId: s.subjectId,
          branch: s.branch,
          year: s.year,
          division: s.division,
          room: s.room,
          startTime: s.startTime,
          endTime: s.endTime,
          status: s.status,
          latitude: s.latitude,
          longitude: s.longitude,
          locationAccuracy: s.locationAccuracy,
          locationCapturedAt: s.locationCapturedAt,
          allowedRadiusMeters: s.allowedRadiusMeters,
        );
      }).toList();

      // 3. Fetch Records directly from MongoDB
      final records = await MongoDbService.getRecordsForStudent(
        rollNumber: student.rollNumber ?? '',
        studentId: student.studentId ?? student.id,
        id: student.id,
      );

      final resolvedRecords = records.map((r) {
        final resolvedName = _resolveSubjectName(r.subject, r.subjectId);
        return AttendanceRecordModel(
          recordId: r.recordId,
          sessionId: r.sessionId,
          studentId: r.studentId,
          studentName: r.studentName,
          rollNumber: r.rollNumber,
          subject: resolvedName.isNotEmpty ? resolvedName : r.subject,
          subjectId: r.subjectId,
          room: r.room,
          timestamp: r.timestamp,
          status: r.status,
          confidenceScore: r.confidenceScore,
          latitude: r.latitude,
          longitude: r.longitude,
          distanceMeters: r.distanceMeters,
          locationVerified: r.locationVerified,
          deviceVerified: r.deviceVerified,
        );
      }).toList();

      _sessions.clear();
      _sessions.addAll(resolvedSessions);

      _studentRecords.clear();
      _studentRecords.addAll(resolvedRecords);

      _isDbLoaded = true;
      _errorMessage = null;
      debugPrint(
          '[AttendanceProvider] Successfully loaded from MongoDB: ${_sessions.length} sessions, ${_studentRecords.length} records, ${_subjectModels.length} subjects');
    } catch (e) {
      debugPrint('[AttendanceProvider] loadAllStudentData error: $e');
      _errorMessage = 'Unable to load attendance data from database.';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  // ─────────────────────────────────────────────
  // FILTER ACTIVE ELIGIBLE SESSIONS
  // ─────────────────────────────────────────────

  List<AttendanceSessionModel> getEligibleSessionsForStudent(
      UserModel? student) {
    if (student == null) return [];
    return _sessions.where((session) {
      return session.calculatedStatus == SessionStatus.active &&
          session.isEligibleForStudent(
            studentYear: student.year,
            studentBranch: student.department ?? student.course,
            studentDivision: student.division,
          );
    }).toList();
  }

  // ─────────────────────────────────────────────
  // MARK ATTENDANCE (STUDENT FLOW)
  // ─────────────────────────────────────────────

  Future<Map<String, dynamic>> verifyAndMarkAttendance({
    required AttendanceSessionModel session,
    required UserModel student,
    String? faceBase64Image,
    File? imageFile,
  }) async {
    _isLoading = true;
    notifyListeners();

    // 1. Check Session Status & Expiration
    if (session.calculatedStatus != SessionStatus.active) {
      _isLoading = false;
      notifyListeners();
      return {
        'success': false,
        'errorType': 'SESSION_EXPIRED',
        'message': 'This attendance session has expired or is not active.',
      };
    }

    // 2. Check Class Eligibility
    if (!session.isEligibleForStudent(
      studentYear: student.year,
      studentBranch: student.department ?? student.course,
      studentDivision: student.division,
    )) {
      _isLoading = false;
      notifyListeners();
      return {
        'success': false,
        'errorType': 'WRONG_CLASS',
        'message': 'This attendance session is not available for your class.',
      };
    }

    // 3. Live GPS Location Verification
    final studentLocation = await LocationService.getCurrentLocation();
    if (!studentLocation.isSuccess || studentLocation.latitude == null) {
      _isLoading = false;
      notifyListeners();
      return {
        'success': false,
        'errorType': 'LOCATION_ERROR',
        'message':
            'Unable to access your current GPS location. Please enable Location services.',
      };
    }

    final distanceMeters = LocationService.calculateDistanceMeters(
      studentLocation.latitude!,
      studentLocation.longitude!,
      session.latitude,
      session.longitude,
    );

    if (distanceMeters > session.allowedRadiusMeters) {
      _isLoading = false;
      notifyListeners();
      return {
        'success': false,
        'errorType': 'WRONG_LOCATION',
        'message':
            'Your location is outside the allowed classroom area (${distanceMeters.toStringAsFixed(0)}m away, allowed: ${session.allowedRadiusMeters.toInt()}m).',
        'distanceMeters': distanceMeters,
      };
    }

    // 4. Trusted Device Verification
    final isDeviceBound =
        await DeviceBindingService.isDeviceBound(student.boundDeviceId);
    if (!isDeviceBound && student.isDeviceBound) {
      _isLoading = false;
      notifyListeners();
      return {
        'success': false,
        'errorType': 'DEVICE_UNVERIFIED',
        'message': 'This device is not registered to your student account.',
      };
    }

    // 5. Check Duplicate Attendance (in-memory + MongoDB collection check)
    final rollNo = student.rollNumber ?? student.studentId ?? student.id;
    final stuId = student.id.trim().isNotEmpty
        ? student.id.trim()
        : (student.studentId?.trim().isNotEmpty == true
            ? student.studentId!.trim()
            : rollNo);
    final alreadyMarkedLocal = _studentRecords.any((r) =>
        r.sessionId == session.sessionId &&
        r.status.toLowerCase() == 'present' &&
        (r.studentId == stuId || r.rollNumber == rollNo));
    final alreadyMarkedDb = alreadyMarkedLocal
        ? true
        : await MongoDbService.isAttendanceAlreadyMarked(
            session.sessionId,
            rollNo,
            studentId: stuId,
          );
    if (alreadyMarkedLocal || alreadyMarkedDb) {
      if (!alreadyMarkedLocal) {
        await loadAllStudentData(student);
      }
      _isLoading = false;
      notifyListeners();
      return {
        'success': false,
        'errorType': 'ALREADY_MARKED',
        'message': 'Attendance has already been marked for this session.',
      };
    }

    // 6. Face Recognition via Backend / n8n Webhook
    final recognitionResult = await ApiService.recognizeFaceForAttendance(
      imageFile: imageFile,
      faceBase64: faceBase64Image,
      studentId: stuId,
      sessionId: session.sessionId,
      latitude: studentLocation.latitude!,
      longitude: studentLocation.longitude!,
      subjectId: session.subjectId.isNotEmpty ? session.subjectId : session.subject,
      subjectName: session.subject,
      studentName: student.name,
      roomNo: session.room,
      rollNumber: rollNo,
      deviceVerified: isDeviceBound || !student.isDeviceBound,
      locationVerified: distanceMeters <= session.allowedRadiusMeters,
      distanceMeters: distanceMeters,
    );

    final double confidence =
        (recognitionResult['confidence'] as num?)?.toDouble() ?? 0.0;
    if (recognitionResult['success'] != true ||
        recognitionResult['isRecognized'] != true ||
        confidence < AppConfig.minimumRecognitionConfidence) {
      _isLoading = false;
      notifyListeners();
      return {
        'success': false,
        'errorType': 'FACE_RECOGNITION_LOW_CONFIDENCE',
        'message': recognitionResult['message'] ??
            'Face verification failed (${confidence.toStringAsFixed(1)}%). Try again in good lighting.',
      };
    }

    // 7. Create New Attendance Record (_id and recordId: studentId_sessionId)
    final recordId = (recognitionResult['recordId']?.toString().isNotEmpty == true)
        ? recognitionResult['recordId'].toString()
        : "${stuId}_${session.sessionId}";
    final newRecord = AttendanceRecordModel(
      recordId: recordId,
      sessionId: session.sessionId,
      studentId: stuId,
      studentName: student.name,
      rollNumber: rollNo,
      subject: session.subject,
      subjectId:
          session.subjectId.isNotEmpty ? session.subjectId : session.subject,
      room: session.room,
      timestamp: recognitionResult['timestamp'] != null
          ? DateTimeUtils.parseToIst(recognitionResult['timestamp'])
          : DateTimeUtils.nowIst(),
      status: recognitionResult['attendance']?.toString() ?? "Present",
      confidenceScore: confidence,
      latitude: studentLocation.latitude ?? 0.0,
      longitude: studentLocation.longitude ?? 0.0,
      distanceMeters: distanceMeters,
      locationVerified: true,
      deviceVerified: true,
    );

    _studentRecords.insert(0, newRecord);

    // Unlinked client-side MongoDB insert (n8n workflow now persists attendance records on success).
    // Kept here for future use if direct client persistence is needed again:
    // try {
    //   await MongoDbService.insertAttendanceRecord(newRecord);
    // } catch (e) {
    //   debugPrint('[AttendanceProvider] insertAttendanceRecord error: $e');
    // }

    _isLoading = false;
    notifyListeners();

    return {
      'success': true,
      'record': newRecord,
      'confidence': confidence,
      'recognizedName': recognitionResult['recognizedName'] ?? student.name,
      'message': 'Attendance marked successfully as Present.',
    };
  }

  // ─────────────────────────────────────────────
  // ─────────────────────────────────────────────
  // FACULTY SESSION MANAGEMENT & ANALYTICS
  // ─────────────────────────────────────────────

  List<SubjectModel> _facultySubjectModels = [];
  List<SubjectModel> get facultySubjectModels => _facultySubjectModels;

  List<AttendanceRecordModel> _facultyRecords = [];
  List<AttendanceRecordModel> get facultyRecords => _facultyRecords;

  int _totalStudentsManaged = 0;
  int get totalStudentsManaged => _totalStudentsManaged;

  double _averageAttendancePercentage = 0.0;
  double get averageAttendancePercentage => _averageAttendancePercentage;

  Future<void> loadSessionsByFaculty(String facultyId,
      {UserModel? faculty, UserModel? facultyUser}) async {
    final activeFac = faculty ?? facultyUser;
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      // 1. Load fresh Subject Map directly from MongoDB
      final subjectMap = await MongoDbService.getSubjectMap(forceRefresh: true);
      _subjectNameMap = subjectMap;

      // 2. Fetch Sessions directly from MongoDB
      final rawSessions = await MongoDbService.getSessionsByFaculty(facultyId);

      // Resolve human-readable subject names
      final resolved = rawSessions.map((s) {
        final resolvedName = _subjectNameMap[s.subjectId] ??
            _subjectNameMap[s.subject] ??
            s.subject;
        return AttendanceSessionModel(
          sessionId: s.sessionId,
          facultyId: s.facultyId,
          facultyName: s.facultyName,
          subject: resolvedName.isNotEmpty ? resolvedName : s.subject,
          subjectId: s.subjectId,
          branch: s.branch,
          year: s.year,
          division: s.division,
          room: s.room,
          startTime: s.startTime,
          endTime: s.endTime,
          status: s.status,
          latitude: s.latitude,
          longitude: s.longitude,
          locationAccuracy: s.locationAccuracy,
          locationCapturedAt: s.locationCapturedAt,
          allowedRadiusMeters: s.allowedRadiusMeters,
        );
      }).toList();

      _sessions.clear();
      _sessions.addAll(resolved);

      // 3. Load all subjects directly from MongoDB subjects collection
      final subjects = await MongoDbService.getSubjects();
      _facultySubjectModels = subjects;
      _subjects = subjects
          .map((s) => s.subjectName)
          .where((n) => n.trim().isNotEmpty)
          .toSet()
          .toList();

      // 4. Fetch records for all faculty sessions to calculate real stats
      final sessionIds = resolved.map((s) => s.sessionId).toList();
      final records = await MongoDbService.getRecordsForSessions(sessionIds);
      _facultyRecords = records;

      // 5. Calculate Total Students Managed & Average Attendance
      final uniqueStudents = <String>{};
      for (final r in records) {
        final id = r.rollNumber.isNotEmpty ? r.rollNumber : r.studentId;
        if (id.isNotEmpty) uniqueStudents.add(id);
      }
      _totalStudentsManaged = uniqueStudents.length;

      if (resolved.isNotEmpty && records.isNotEmpty) {
        final presentRecords =
            records.where((r) => r.status.toLowerCase() == 'present').length;
        _averageAttendancePercentage =
            (presentRecords / records.length) * 100.0;
        if (_averageAttendancePercentage > 100.0)
          _averageAttendancePercentage = 100.0;
      } else {
        _averageAttendancePercentage = 0.0;
      }

      _isDbLoaded = true;
    } catch (e) {
      debugPrint('[AttendanceProvider] loadSessionsByFaculty error: $e');
      _errorMessage = 'Failed to load faculty sessions from database.';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> loadSubjects() async {
    final subs = await MongoDbService.getSubjects();
    _subjectModels = subs;
    _subjects = subs.map((s) => s.subjectName).toList();
    _subjectNameMap = {
      for (var s in subs) s.subjectId: s.subjectName,
      for (var s in subs) s.id: s.subjectName,
    };
    notifyListeners();
  }

  Future<bool> createAttendanceSession({
    required String facultyId,
    required String facultyName,
    required String subject,
    String? subjectId,
    required String branch,
    required String year,
    required String division,
    required String room,
    required DateTime startTime,
    required DateTime endTime,
    required double allowedRadiusMeters,
    double latitude = 0.0,
    double longitude = 0.0,
    double accuracy = 10.0,
  }) async {
    _isLoading = true;
    notifyListeners();

    try {
      final now = DateTimeUtils.nowIst();
      String sStatus = 'active';
      if (now.isBefore(startTime)) {
        sStatus = 'upcoming';
      } else if (now.isAfter(endTime)) {
        sStatus = 'expired';
      }

      final newSession = AttendanceSessionModel(
        sessionId: "SESS-${now.millisecondsSinceEpoch}",
        facultyId: facultyId,
        facultyName: facultyName,
        subject: subject,
        subjectId: subjectId ?? subject,
        branch: branch,
        year: year,
        division: division,
        room: room,
        startTime: startTime,
        endTime: endTime,
        status: sStatus,
        latitude: latitude,
        longitude: longitude,
        locationAccuracy: accuracy,
        locationCapturedAt: now,
        allowedRadiusMeters: allowedRadiusMeters,
      );

      // Save directly to MongoDB attendance_sessions collection
      final success = await MongoDbService.insertSession(newSession);

      if (success) {
        _sessions.insert(0, newSession);
        notifyListeners();
      }

      _isLoading = false;
      notifyListeners();
      return success;
    } catch (e) {
      debugPrint('[AttendanceProvider] createAttendanceSession error: $e');
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }
}
