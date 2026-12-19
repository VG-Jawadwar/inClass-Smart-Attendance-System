import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:mongo_dart/mongo_dart.dart';
import '../config/app_config.dart';
import '../config/date_time_utils.dart';
import '../models/user_model.dart';
import '../models/session_model.dart';
import '../models/attendance_record.dart';
import '../models/subject_model.dart';

/// MongoDB Database Service — directly queries MongoDB collections
class MongoDbService {
  static Db? _db;
  static Completer<bool>? _connectionCompleter;
  static Timer? _heartbeatTimer;
  static DateTime _lastSuccessfulOp = DateTime.fromMillisecondsSinceEpoch(0);
  static final ValueNotifier<int> dbChangeVersion = ValueNotifier<int>(0);

  static void notifyDbChanged() {
    dbChangeVersion.value++;
  }

  static DbCollection get _students => _db!.collection('students');
  static DbCollection get _faculty => _db!.collection('faculty');
  static DbCollection get _sessions => _db!.collection('attendance_sessions');
  static DbCollection get _records => _db!.collection('attendance_records');
  static DbCollection get _subjects => _db!.collection('subjects');

  /// Robust connection check: verifies state, native isConnected, and active masterConnection
  static bool get isConnected {
    if (_db == null) return false;
    try {
      return _db!.state == State.open &&
          _db!.isConnected &&
          _db!.masterConnection.connected;
    } catch (_) {
      return false;
    }
  }

  /// Builds a sanitized MongoDB Atlas connection URI ensuring database name is specified
  static String _buildUri() {
    String uri = AppConfig.mongoDbUri.trim();
    if (uri.isEmpty) return '';
    if (!uri.contains('/${AppConfig.mongoDbName}')) {
      if (uri.contains('.mongodb.net/?')) {
        uri = uri.replaceFirst(
            '.mongodb.net/?', '.mongodb.net/${AppConfig.mongoDbName}?');
      } else if (uri.endsWith('.mongodb.net') ||
          uri.endsWith('.mongodb.net/')) {
        uri = '${uri.replaceAll(RegExp(r'/+$'), '')}/${AppConfig.mongoDbName}';
      }
    }
    // Ensure authSource=admin and tls=true are specified for Atlas accounts
    if (!uri.contains('authSource=')) {
      final sep = uri.contains('?') ? '&' : '?';
      uri = '$uri${sep}authSource=admin';
    }
    if (!uri.contains('tls=') && !uri.contains('ssl=')) {
      final sep = uri.contains('?') ? '&' : '?';
      uri = '$uri${sep}tls=true';
    }
    return uri;
  }

  /// Start persistent heartbeat keep-alive
  static void startHeartbeat() {
    _heartbeatTimer?.cancel();
    _heartbeatTimer = Timer.periodic(const Duration(seconds: 20), (_) async {
      await ensureActiveConnection();
    });
  }

  /// Health-check ping to keep the TCP socket alive and recover from sleep/backgrounding
  static Future<bool> ensureActiveConnection() async {
    if (!isConnected) {
      debugPrint('[MongoDB KeepAlive] Socket disconnected. Auto-reconnecting...');
      return reconnect();
    }
    try {
      await _db!.executeDbCommand(DbCommand.createPingCommand(_db!)).timeout(const Duration(seconds: 4));
      return true;
    } catch (e) {
      debugPrint('[MongoDB KeepAlive] Ping error: $e. Re-opening socket...');
      return reconnect();
    }
  }

  /// Re-establish primary link using await db.open(secure: true) (Issue #198)
  static Future<bool> reconnect() async {
    if (_connectionCompleter != null && !_connectionCompleter!.isCompleted) {
      return _connectionCompleter!.future;
    }

    final completer = Completer<bool>();
    _connectionCompleter = completer;

    try {
      // Close any stale/half-open Db instance before creating a fresh Atlas connection.
      // Calling open() again on a socket that was reset by peer leaves dead state.
      if (_db != null) {
        try {
          await _db!.close().timeout(const Duration(seconds: 2));
        } catch (_) {}
        _db = null;
      }

      final uri = _buildUri();
      if (uri.isEmpty) {
        debugPrint('[MongoDB] MONGODB_URI is not configured in .env');
        if (!completer.isCompleted) completer.complete(false);
        return false;
      }
      final redactedUri = uri.replaceFirst(RegExp(r'://[^@]+@'), '://***:***@');
      debugPrint('[MongoDB] Creating fresh Atlas connection: $redactedUri');
      final newDb = await Db.create(uri);
      await newDb.open(secure: true).timeout(const Duration(seconds: 15));

      if (newDb.state != State.open ||
          !newDb.isConnected ||
          !newDb.masterConnection.connected) {
        throw Exception('Master connection not established after open');
      }

      _db = newDb;
      _lastSuccessfulOp = DateTime.now();
      debugPrint('[MongoDB] Persistent connection re-established with ${_db!.databaseName}');
      startHeartbeat();

      if (!completer.isCompleted) completer.complete(true);
      return true;
    } catch (e) {
      debugPrint('[MongoDB] Reconnect error: $e');
      try {
        await _db?.close();
      } catch (_) {}
      _db = null;
      if (!completer.isCompleted) completer.complete(false);
      return false;
    }
  }

  /// Connect to MongoDB Atlas with synchronized locking
  static Future<bool> connect({bool force = false}) async {
    if (!force && isConnected) {
      return true;
    }
    return reconnect();
  }

  static Future<void> disconnect() async {
    _heartbeatTimer?.cancel();
    _heartbeatTimer = null;
    try {
      await _db?.close();
    } catch (_) {}
    _db = null;
  }

  /// Ensure connection before any operation; proactively verifies idle sockets
  static Future<bool> _ensureConnected() async {
    if (!isConnected) {
      return reconnect();
    }
    if (DateTime.now().difference(_lastSuccessfulOp).inSeconds > 15) {
      return ensureActiveConnection();
    }
    return true;
  }

  /// Bulletproof wrapper that retries up to 3 times with automatic reconnection (Issue #198)
  static Future<T> _runWithRetry<T>(
      Future<T> Function() action, T fallback) async {
    for (int attempt = 0; attempt < 3; attempt++) {
      try {
        if (!await _ensureConnected()) {
          if (attempt == 2) return fallback;
          await Future.delayed(const Duration(milliseconds: 400));
          continue;
        }
        final result = await action();
        _lastSuccessfulOp = DateTime.now();
        return result;
      } catch (e) {
        debugPrint('[MongoDB] Operation error on attempt $attempt: $e');
        final errStr = e.toString().toLowerCase();
        if (errStr.contains('no master connection') ||
            errStr.contains('connection abort') ||
            errStr.contains('connectionexception') ||
            errStr.contains('reset by peer') ||
            errStr.contains('broken pipe') ||
            errStr.contains('socketexception') ||
            errStr.contains('closed') ||
            errStr.contains('connection refused') ||
            errStr.contains('mongodarterror')) {
          debugPrint('[MongoDB] Mid-session connection drop detected. Re-opening primary link...');
          await reconnect();
        }
        if (attempt == 2) return fallback;
        await Future.delayed(const Duration(milliseconds: 400));
      }
    }
    return fallback;
  }

  // ─────────────────────────────────────────────
  // 1. STUDENTS COLLECTION (Direct Database Authentication)
  // ─────────────────────────────────────────────

  /// Convert MongoDB student document into UserModel
  static UserModel studentDocToUserModel(Map<String, dynamic> doc) {
    return UserModel.fromJson(doc);
  }

  /// Query MongoDB students collection directly by rollNumber, email, studentId, or _id
  static Future<Map<String, dynamic>?> getStudentDocByIdentifier(
      String identifier) async {
    return _runWithRetry<Map<String, dynamic>?>(() async {
      final trimmed = identifier.trim();
      final parsedInt = int.tryParse(trimmed);

      ObjectId? objId;
      try {
        if (trimmed.length == 24) {
          objId = ObjectId.fromHexString(trimmed);
        }
      } catch (_) {}

      final query = {
        r'$or': [
          {'rollNumber': trimmed},
          {
            'rollNumber': {
              r'$regex': '^${RegExp.escape(trimmed)}\$',
              r'$options': 'i'
            }
          },
          if (parsedInt != null) {'rollNumber': parsedInt},
          {'roll_no': trimmed},
          {
            'roll_no': {
              r'$regex': '^${RegExp.escape(trimmed)}\$',
              r'$options': 'i'
            }
          },
          if (parsedInt != null) {'roll_no': parsedInt},
          {'email': trimmed},
          {
            'email': {
              r'$regex': '^${RegExp.escape(trimmed)}\$',
              r'$options': 'i'
            }
          },
          {'studentId': trimmed},
          {
            'studentId': {
              r'$regex': '^${RegExp.escape(trimmed)}\$',
              r'$options': 'i'
            }
          },
          {'student_id': trimmed},
          {'prn': trimmed},
          if (objId != null) {'_id': objId},
          {'_id': trimmed},
        ]
      };

      return await _students.findOne(query);
    }, null);
  }

  static Future<UserModel?> getStudentByRollNumber(String rollNumber) async {
    final doc = await getStudentDocByIdentifier(rollNumber);
    if (doc == null) return null;
    return studentDocToUserModel(doc);
  }

  static Future<UserModel?> getStudentByEmail(String email) async {
    final doc = await getStudentDocByEmail(email);
    if (doc == null) return null;
    return studentDocToUserModel(doc);
  }

  /// Query MongoDB students collection strictly by email (case-insensitive)
  static Future<Map<String, dynamic>?> getStudentDocByEmail(String email) async {
    return _runWithRetry<Map<String, dynamic>?>(() async {
      final trimmed = email.trim();
      if (trimmed.isEmpty) return null;
      return await _students.findOne({
        r'$or': [
          {'email': trimmed},
          {
            'email': {
              r'$regex': '^${RegExp.escape(trimmed)}\$',
              r'$options': 'i',
            }
          },
        ],
      });
    }, null);
  }

  /// Update student device binding directly in MongoDB
  static Future<bool> updateStudentDevice(
      String identifier, String deviceId) async {
    return _runWithRetry(() async {
      final trimmed = identifier.trim();
      final parsedInt = int.tryParse(trimmed);

      ObjectId? objId;
      try {
        if (trimmed.length == 24) {
          objId = ObjectId.fromHexString(trimmed);
        }
      } catch (_) {}

      final selector = {
        r'$or': [
          {'rollNumber': trimmed},
          {
            'rollNumber': {
              r'$regex': '^${RegExp.escape(trimmed)}\$',
              r'$options': 'i'
            }
          },
          if (parsedInt != null) {'rollNumber': parsedInt},
          {'roll_no': trimmed},
          {
            'roll_no': {
              r'$regex': '^${RegExp.escape(trimmed)}\$',
              r'$options': 'i'
            }
          },
          if (parsedInt != null) {'roll_no': parsedInt},
          {'studentId': trimmed},
          {'email': trimmed},
          {
            'email': {
              r'$regex': '^${RegExp.escape(trimmed)}\$',
              r'$options': 'i'
            }
          },
          if (objId != null) {'_id': objId},
          {'_id': trimmed},
        ]
      };

      await _students.updateOne(
        selector,
        modify
            .set('deviceId', deviceId)
            .set('boundDeviceId', deviceId)
            .set('isDeviceBound', true),
      );
      return true;
    }, false);
  }

  static Future<bool> insertStudent(UserModel user, {String? password}) async {
    return _runWithRetry(() async {
      final nowUtc = DateTime.now().toUtc();
      final doc = <String, dynamic>{
        '_id': user.id,
        'name': user.name,
        'email': user.email,
        'Password': (password != null && password.isNotEmpty)
            ? password
            : user.name.split(RegExp(r'\s+')).first,
        'mobile': user.mobile,
        'rollNumber': user.rollNumber ?? '',
        'course': user.course ?? '',
        'year': user.year ?? '',
        'division': user.division ?? '',
        'department': user.department ?? '',
        'isFaceRegistered': user.isFaceRegistered,
        'isDeviceBound': user.isDeviceBound,
        'deviceId': user.boundDeviceId ?? '',
        'role': user.role.name,
        'isActive': user.isActive,
        'createdAt': nowUtc,
        'updatedAt': nowUtc,
      };
      await _students.insertOne(doc);
      notifyDbChanged();
      return true;
    }, false);
  }

  // ─────────────────────────────────────────────
  // 2. FACULTY COLLECTION
  // ─────────────────────────────────────────────

  static UserModel facultyDocToUserModel(Map<String, dynamic> doc) {
    return UserModel.fromJson(doc);
  }

  static Future<Map<String, dynamic>?> getFacultyDocByIdentifier(
      String identifier) async {
    return _runWithRetry<Map<String, dynamic>?>(() async {
      final trimmed = identifier.trim();
      final query = {
        r'$or': [
          {'facultyId': trimmed},
          {
            'facultyId': {
              r'$regex': '^${RegExp.escape(trimmed)}\$',
              r'$options': 'i',
            }
          },
          {'_id': trimmed},
          {'email': trimmed},
          {
            'email': {
              r'$regex': '^${RegExp.escape(trimmed)}\$',
              r'$options': 'i',
            }
          },
          {'mobile': trimmed},
        ]
      };
      return await _faculty.findOne(query);
    }, null);
  }

  /// Query MongoDB faculty collection strictly by email (case-insensitive)
  static Future<Map<String, dynamic>?> getFacultyDocByEmail(String email) async {
    return _runWithRetry<Map<String, dynamic>?>(() async {
      final trimmed = email.trim();
      if (trimmed.isEmpty) return null;
      return await _faculty.findOne({
        r'$or': [
          {'email': trimmed},
          {
            'email': {
              r'$regex': '^${RegExp.escape(trimmed)}\$',
              r'$options': 'i',
            }
          },
        ],
      });
    }, null);
  }

  static Future<bool> insertFaculty(UserModel user, {String? password}) async {
    return _runWithRetry(() async {
      final doc = <String, dynamic>{
        '_id': user.id,
        'name': user.name,
        'email': user.email,
        'mobile': user.mobile,
        'role': user.role.name,
        'facultyId': user.facultyId,
        'department': user.department,
        'designation': user.designation,
        'subjectIds': user.subjectsHandled ?? <String>[],
        'isActive': user.isActive,
      };
      if (password != null && password.isNotEmpty) {
        doc['password'] = password;
      }
      await _faculty.insertOne(doc);
      return true;
    }, false);
  }

  // ─────────────────────────────────────────────
  // 3. SESSIONS COLLECTION
  // ─────────────────────────────────────────────

  static Future<List<AttendanceSessionModel>> getSessionsForStudent({
    required String year,
    required String division,
    required String branch,
    UserModel? student,
  }) async {
    return _runWithRetry(() async {
      final docs = await _sessions
          .find(where.sortBy('startTime', descending: true).limit(50))
          .toList();

      final list = docs.map((d) => AttendanceSessionModel.fromJson(d)).toList();
      final trimmedYear = year.trim().toLowerCase();
      final trimmedDiv = division.trim().toLowerCase();

      if (trimmedYear.isEmpty && trimmedDiv.isEmpty) {
        return list;
      }

      final filtered = list.where((s) {
        final sYear = s.year.trim().toLowerCase();
        final sDiv = s.division.trim().toLowerCase();

        final yearMatch = trimmedYear.isEmpty ||
            sYear.isEmpty ||
            sYear == trimmedYear ||
            (trimmedYear == 'se' &&
                (sYear.contains('se') || sYear.contains('second'))) ||
            (trimmedYear == 'te' &&
                (sYear.contains('te') || sYear.contains('third'))) ||
            (trimmedYear == 'be' &&
                (sYear.contains('be') || sYear.contains('final')));

        final divMatch =
            trimmedDiv.isEmpty || sDiv.isEmpty || sDiv == trimmedDiv;
        return yearMatch && divMatch;
      }).toList();

      return filtered.isNotEmpty ? filtered : list;
    }, <AttendanceSessionModel>[]);
  }

  static Future<bool> insertSession(AttendanceSessionModel session) async {
    return _runWithRetry(() async {
      await _sessions.insertOne(session.toJson());
      notifyDbChanged();
      return true;
    }, false);
  }

  /// Persist any transitioned session statuses (upcoming -> active -> expired) to MongoDB
  static Future<bool> syncSessionStatuses(List<AttendanceSessionModel> sessions) async {
    bool anyUpdated = false;
    for (final s in sessions) {
      if (s.sessionId.isEmpty) continue;
      final stored = s.status.trim().toLowerCase();
      if (stored == 'closed' || stored == 'cancelled') continue;
      final computed = s.calculatedStatus.name;
      if (stored != computed) {
        final ok = await _runWithRetry(() async {
          await _sessions.updateOne(
            where.eq('sessionId', s.sessionId),
            modify.set('status', computed),
          );
          return true;
        }, false);
        if (ok) anyUpdated = true;
      }
    }
    return anyUpdated;
  }

  static Future<List<AttendanceSessionModel>> getSessionsByFaculty(
      String facultyId) async {
    return _runWithRetry(() async {
      final trimmed = facultyId.trim().toLowerCase();
      final docs = await _sessions
          .find(where.sortBy('startTime', descending: true).limit(100))
          .toList();
      final subMap = await getSubjectMap();
      final all = docs.map((d) => sessionDocToModel(d, subMap)).toList();
      await syncSessionStatuses(all);
      if (trimmed.isEmpty) return all;

      final byFac = all.where((s) {
        final fId = s.facultyId.trim().toLowerCase();
        return fId == trimmed ||
            fId.contains(trimmed) ||
            trimmed.contains(fId) ||
            s.sessionId.toLowerCase() == trimmed;
      }).toList();

      return byFac;
    }, <AttendanceSessionModel>[]);
  }

  static Future<List<UserModel>> getStudentsByClass({
    String? year,
    String? division,
    String? department,
  }) async {
    return _runWithRetry(() async {
      final docs = await _students.find().toList();
      final allStudents = docs.map((d) => studentDocToUserModel(d)).toList();

      final trimmedYear = year?.trim().toLowerCase() ?? '';
      final trimmedDiv = division?.trim().toLowerCase() ?? '';
      final trimmedDept = department?.trim().toLowerCase() ?? '';

      return allStudents.where((stu) {
        final sYear = stu.year?.trim() ?? '';
        final sDiv = stu.division?.trim().toLowerCase() ?? '';
        final sDept = (stu.department ?? stu.course)?.trim() ?? '';

        final yearMatch = trimmedYear.isEmpty ||
            (sYear.isNotEmpty && AttendanceSessionModel.yearsMatch(sYear, trimmedYear));
        final divMatch = trimmedDiv.isEmpty ||
            (sDiv.isNotEmpty && sDiv == trimmedDiv);
        final deptMatch = trimmedDept.isEmpty ||
            (sDept.isNotEmpty && AttendanceSessionModel.departmentsMatch(sDept, trimmedDept));

        return yearMatch && divMatch && deptMatch;
      }).toList();
    }, <UserModel>[]);
  }

  static Future<List<UserModel>> getAllStudents() async {
    return _runWithRetry(() async {
      final docs = await _students.find().toList();
      return docs.map((d) => studentDocToUserModel(d)).toList();
    }, <UserModel>[]);
  }

  static Future<List<SubjectModel>> getSubjectsForFaculty(
      List<String> subjectIds) async {
    return _runWithRetry(() async {
      final allSubs = await getSubjects();
      if (subjectIds.isEmpty) return allSubs;

      final trimmedSet = subjectIds.map((s) => s.trim().toLowerCase()).toSet();
      final filtered = allSubs.where((sub) {
        final id = sub.subjectId.trim().toLowerCase();
        final rawId = sub.id.trim().toLowerCase();
        final code = sub.subjectCode.trim().toLowerCase();
        final name = sub.subjectName.trim().toLowerCase();
        return trimmedSet.contains(id) ||
            trimmedSet.contains(rawId) ||
            trimmedSet.contains(code) ||
            trimmedSet.contains(name);
      }).toList();

      return filtered.isNotEmpty ? filtered : allSubs;
    }, <SubjectModel>[]);
  }

  static Future<List<AttendanceRecordModel>> getRecordsForSessions(
      List<String> sessionIds) async {
    if (sessionIds.isEmpty) return [];
    return _runWithRetry(() async {
      final docs = await _records.find(where.oneFrom('sessionId', sessionIds)).toList();
      final subMap = await getSubjectMap();
      return docs.map((d) => recordDocToModel(d, subMap)).toList();
    }, <AttendanceRecordModel>[]);
  }

  // ─────────────────────────────────────────────
  // 4. ATTENDANCE RECORDS COLLECTION
  // ─────────────────────────────────────────────

  static Future<List<AttendanceRecordModel>> getRecordsForStudent({
    required String rollNumber,
    String? studentId,
    String? id,
  }) async {
    return _runWithRetry(() async {
      final trimmedRoll = rollNumber.trim();
      final parsedRoll = int.tryParse(trimmedRoll);
      final trimmedStuId = studentId?.trim() ?? '';
      final trimmedId = id?.trim() ?? '';

      final orConditions = <Map<String, dynamic>>[];

      if (trimmedRoll.isNotEmpty) {
        orConditions.add({'rollNumber': trimmedRoll});
        if (parsedRoll != null) orConditions.add({'rollNumber': parsedRoll});
        orConditions.add({'roll_no': trimmedRoll});
        if (parsedRoll != null) orConditions.add({'roll_no': parsedRoll});
        orConditions.add({'studentId': trimmedRoll});
        orConditions.add({'studentId': 'STU-$trimmedRoll'});
      }

      if (trimmedStuId.isNotEmpty && trimmedStuId != trimmedRoll) {
        orConditions.add({'studentId': trimmedStuId});
        orConditions.add({'rollNumber': trimmedStuId});
      }

      if (trimmedId.isNotEmpty &&
          trimmedId != trimmedRoll &&
          trimmedId != trimmedStuId) {
        orConditions.add({'studentId': trimmedId});
        orConditions.add({'rollNumber': trimmedId});
        orConditions.add({'_id': trimmedId});
      }

      final query = orConditions.isNotEmpty
          ? {r'$or': orConditions}
          : <String, dynamic>{};
      final docs =
          await _records.find(query.isNotEmpty ? query : null).toList();
      final subMap = await getSubjectMap();
      return docs.map((d) => recordDocToModel(d, subMap)).toList();
    }, <AttendanceRecordModel>[]);
  }

  static Future<List<AttendanceRecordModel>> getRecordsByStudentRollNo(
      String rollNumber) async {
    return getRecordsForStudent(rollNumber: rollNumber);
  }

  static Future<List<AttendanceRecordModel>> getRecordsBySessionId(
      String sessionId) async {
    return _runWithRetry(() async {
      final trimmed = sessionId.trim();
      final docs = await _records.find(where.eq('sessionId', trimmed)).toList();
      return docs.map((d) => AttendanceRecordModel.fromJson(d)).toList();
    }, <AttendanceRecordModel>[]);
  }

  static Future<bool> insertAttendanceRecord(
      AttendanceRecordModel record) async {
    return _runWithRetry(() async {
      await _records.insertOne(record.toJson());
      notifyDbChanged();
      return true;
    }, false);
  }

  static Future<bool> isAttendanceAlreadyMarked(
      String sessionId, String rollNumber, {String? studentId}) async {
    return _runWithRetry(() async {
      final trimmed = rollNumber.trim();
      final parsedInt = int.tryParse(trimmed);
      final trimmedStu = studentId?.trim() ?? '';

      final query = {
        'sessionId': sessionId.trim(),
        r'$or': [
          if (trimmed.isNotEmpty) {'rollNumber': trimmed},
          if (parsedInt != null) {'rollNumber': parsedInt},
          if (trimmed.isNotEmpty) {'roll_no': trimmed},
          if (parsedInt != null) {'roll_no': parsedInt},
          if (trimmed.isNotEmpty) {'studentId': trimmed},
          if (trimmed.isNotEmpty) {'studentId': 'STU-$trimmed'},
          if (trimmedStu.isNotEmpty) {'studentId': trimmedStu},
          if (trimmedStu.isNotEmpty) {'_id': '${trimmedStu}_${sessionId.trim()}'},
        ]
      };

      final doc = await _records.findOne(query);
      return doc != null;
    }, false);
  }

  /// Mark student attendance manually directly in MongoDB (Faculty Control)
  static Future<bool> markStudentAttendance({
    required String studentId,
    required String rollNumber,
    required String studentName,
    required String sessionId,
    required String subjectId,
    required String subjectName,
    String? room,
  }) async {
    return _runWithRetry(() async {
      final trimmedSess = sessionId.trim();
      final trimmedRoll = rollNumber.trim();
      final trimmedStu = studentId.trim();

      // Duplicate prevention
      final alreadyMarked = await isAttendanceAlreadyMarked(trimmedSess, trimmedRoll.isNotEmpty ? trimmedRoll : trimmedStu);
      if (alreadyMarked) return false;

      final now = DateTimeUtils.nowIst();
      final recordId = '${trimmedStu.isNotEmpty ? trimmedStu : trimmedRoll}_$trimmedSess';

      final record = AttendanceRecordModel(
        recordId: recordId,
        sessionId: trimmedSess,
        studentId: trimmedStu.isNotEmpty ? trimmedStu : (trimmedRoll.isNotEmpty ? 'STU-$trimmedRoll' : 'STU'),
        studentName: studentName.trim(),
        rollNumber: trimmedRoll,
        subject: subjectName.trim(),
        subjectId: subjectId.trim(),
        room: room?.trim() ?? '',
        timestamp: now,
        status: 'Present',
        confidenceScore: 1.0,
        latitude: 0.0,
        longitude: 0.0,
        distanceMeters: 0.0,
        locationVerified: true,
        deviceVerified: true,
      );

      final doc = record.toJson();
      doc['_id'] = recordId;
      await _records.insertOne(doc);
      notifyDbChanged();
      return true;
    }, false);
  }

  /// Unmark student attendance manually directly in MongoDB (Faculty Control)
  /// Removes the attendance record so the student is treated as Absent
  static Future<bool> unmarkStudentAttendance({
    required String studentId,
    required String rollNumber,
    required String sessionId,
  }) async {
    return _runWithRetry(() async {
      final trimmedSess = sessionId.trim();
      final trimmedRoll = rollNumber.trim();
      final trimmedStu = studentId.trim();
      final recId = '${trimmedStu}_$trimmedSess';
      final recIdAlt = '${trimmedRoll}_$trimmedSess';

      final parsedInt = int.tryParse(trimmedRoll);

      final query = {
        'sessionId': trimmedSess,
        r'$or': [
          {'_id': recId},
          {'_id': recIdAlt},
          {'recordId': recId},
          {'recordId': recIdAlt},
          if (trimmedStu.isNotEmpty) {'studentId': trimmedStu},
          if (trimmedRoll.isNotEmpty) {'rollNumber': trimmedRoll},
          if (parsedInt != null) {'rollNumber': parsedInt},
        ]
      };

      final result = await _records.remove(query);
      final ok = result['ok'] == 1.0 || result['n'] > 0;
      if (ok) notifyDbChanged();
      return ok;
    }, false);
  }

  /// Query all conducted sessions applicable to a student's class, year, and department
  static Future<List<AttendanceSessionModel>> getSessionsForStudentClass({
    required String year,
    required String division,
    String? department,
  }) async {
    return _runWithRetry(() async {
      final trimmedYear = year.trim();
      final trimmedDiv = division.trim();
      final trimmedDept = department?.trim() ?? '';

      final docs = await _sessions
          .find(where.sortBy('startTime', descending: true).limit(300))
          .toList();
      final subMap = await getSubjectMap();
      final all = docs.map((d) => sessionDocToModel(d, subMap)).toList();
      await syncSessionStatuses(all);

      if (trimmedYear.isEmpty && trimmedDiv.isEmpty && trimmedDept.isEmpty) {
        return all;
      }

      return all.where((s) {
        return s.isEligibleForStudent(
          studentYear: trimmedYear,
          studentBranch: trimmedDept,
          studentDivision: trimmedDiv,
        );
      }).toList();
    }, <AttendanceSessionModel>[]);
  }

  // ─────────────────────────────────────────────
  // 5. SUBJECTS COLLECTION
  // ─────────────────────────────────────────────

  static Future<List<String>> getAllSubjectNames() async {
    return _runWithRetry(() async {
      final docs = await _subjects.find().toList();
      return docs
          .map((d) => (d['subjectName'] ??
                  d['name'] ??
                  d['subject'] ??
                  d['subjectCode'] ??
                  '')
              .toString())
          .where((s) => s.isNotEmpty)
          .toSet()
          .toList();
    }, <String>[]);
  }

  static Future<List<SubjectModel>> getSubjects(
      {String? year, String? department}) async {
    return _runWithRetry(() async {
      final query = <String, dynamic>{};
      if (year != null && year.trim().isNotEmpty) {
        query['year'] = year.trim();
      }
      final docs =
          await _subjects.find(query.isNotEmpty ? query : null).toList();
      return docs.map((d) => SubjectModel.fromJson(d)).toList();
    }, <SubjectModel>[]);
  }

  static Map<String, String>? _cachedSubjectMap;

  static Future<Map<String, String>> getSubjectMap({bool forceRefresh = false}) async {
    if (!forceRefresh && _cachedSubjectMap != null && _cachedSubjectMap!.isNotEmpty) {
      return _cachedSubjectMap!;
    }
    return _runWithRetry(() async {
      final docs = await _subjects.find().toList();
      final map = <String, String>{};
      for (final d in docs) {
        final id = (d['subjectId'] ?? '').toString().trim();
        final rawId = (d['_id'] ?? '').toString().trim();
        final code = (d['subjectCode'] ?? d['code'] ?? '').toString().trim();
        final name = (d['subjectName'] ?? d['name'] ?? d['subject'] ?? '').toString().trim();

        // Best human-readable display name (prefer subjectName, fallback to code)
        final bestName = name.isNotEmpty ? name : (code.isNotEmpty ? code : id);
        if (bestName.isEmpty) continue;

        if (id.isNotEmpty) {
          map[id] = bestName;
          map[id.toLowerCase()] = bestName;
          map[id.toUpperCase()] = bestName;
        }
        if (rawId.isNotEmpty) {
          map[rawId] = bestName;
          map[rawId.toLowerCase()] = bestName;
          map[rawId.toUpperCase()] = bestName;
        }
        if (code.isNotEmpty) {
          map[code] = bestName;
          map[code.toLowerCase()] = bestName;
          map[code.toUpperCase()] = bestName;
        }
        if (name.isNotEmpty) {
          map[name] = bestName;
          map[name.toLowerCase()] = bestName;
          map[name.toUpperCase()] = bestName;
        }
      }
      _cachedSubjectMap = map;
      return map;
    }, <String, String>{});
  }

  /// Helper to convert a raw MongoDB session document into AttendanceSessionModel
  /// with its subject resolved to the actual human-readable subject name from the database.
  static AttendanceSessionModel sessionDocToModel(
    Map<String, dynamic> d, [
    Map<String, String>? subMap,
  ]) {
    final sess = AttendanceSessionModel.fromJson(d);
    if (subMap != null && subMap.isNotEmpty) {
      final key1 = sess.subject.trim();
      final key2 = sess.subjectId.trim();
      final resolved = subMap[key1] ??
          subMap[key1.toLowerCase()] ??
          subMap[key2] ??
          subMap[key2.toLowerCase()] ??
          sess.subject;
      if (resolved.isNotEmpty && resolved != sess.subject) {
        return AttendanceSessionModel(
          sessionId: sess.sessionId,
          facultyId: sess.facultyId,
          facultyName: sess.facultyName,
          subject: resolved,
          subjectId: sess.subjectId,
          branch: sess.branch,
          year: sess.year,
          division: sess.division,
          room: sess.room,
          startTime: sess.startTime,
          endTime: sess.endTime,
          status: sess.status,
          latitude: sess.latitude,
          longitude: sess.longitude,
          locationAccuracy: sess.locationAccuracy,
          locationCapturedAt: sess.locationCapturedAt,
          allowedRadiusMeters: sess.allowedRadiusMeters,
        );
      }
    }
    return sess;
  }

  /// Helper to convert a raw MongoDB attendance record document into AttendanceRecordModel
  /// with its subject resolved to the human-readable subject name.
  static AttendanceRecordModel recordDocToModel(
    Map<String, dynamic> d, [
    Map<String, String>? subMap,
  ]) {
    final rec = AttendanceRecordModel.fromJson(d);
    if (subMap != null && subMap.isNotEmpty) {
      final key1 = rec.subject.trim();
      final key2 = rec.subjectId.trim();
      final resolved = subMap[key1] ??
          subMap[key1.toLowerCase()] ??
          subMap[key2] ??
          subMap[key2.toLowerCase()] ??
          rec.subject;
      if (resolved.isNotEmpty && resolved != rec.subject) {
        return AttendanceRecordModel(
          recordId: rec.recordId,
          sessionId: rec.sessionId,
          studentId: rec.studentId,
          studentName: rec.studentName,
          rollNumber: rec.rollNumber,
          subject: resolved,
          subjectId: rec.subjectId,
          room: rec.room,
          timestamp: rec.timestamp,
          status: rec.status,
          confidenceScore: rec.confidenceScore,
          latitude: rec.latitude,
          longitude: rec.longitude,
          distanceMeters: rec.distanceMeters,
          locationVerified: rec.locationVerified,
          deviceVerified: rec.deviceVerified,
        );
      }
    }
    return rec;
  }
}
