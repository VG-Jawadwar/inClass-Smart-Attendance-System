import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import '../config/app_config.dart';
import '../models/user_model.dart';
import '../models/session_model.dart';
import '../models/attendance_record.dart';
import '../models/subject_model.dart';

class ApiService {
  static const Duration _defaultTimeout = Duration(seconds: 15);

  /// Helper to unwrap n8n payload structures like [{...}], {json: {...}}, {body: {...}}, etc.
  static dynamic unwrapPayload(dynamic obj) {
    if (obj == null) return {};
    if (obj is List) {
      return obj.isNotEmpty ? unwrapPayload(obj.first) : {};
    }
    if (obj is Map) {
      if (obj.containsKey('json')) return unwrapPayload(obj['json']);
      if (obj.containsKey('body')) return unwrapPayload(obj['body']);
      if (obj.containsKey('data')) return unwrapPayload(obj['data']);
      if (obj.containsKey('result')) return unwrapPayload(obj['result']);
      if (obj.containsKey('payload')) return unwrapPayload(obj['payload']);
    }
    return obj;
  }

  /// Extracts a clean, human-readable error message without raw Map/stack traces.
  static String? _extractReadableErrorMessage(dynamic raw) {
    final obj = raw is List && raw.isNotEmpty ? raw.first : raw;
    if (obj is! Map) return null;

    // 1. Check n8n AxiosError `details.body.error` / `details.description`
    final details = obj['details'];
    if (details is Map) {
      final body = details['body'];
      if (body is Map) {
        final bodyErr = body['error'] ?? body['message'] ?? body['detail'];
        if (bodyErr is String && bodyErr.trim().isNotEmpty) {
          return bodyErr.trim();
        }
      }
      final desc = details['description'];
      if (desc is String && desc.trim().isNotEmpty) {
        return desc.trim();
      }
    }

    // 2. Check `error` (String or nested AxiosError Map)
    final err = obj['error'];
    if (err is String && err.trim().isNotEmpty) {
      return err.trim();
    }
    if (err is Map) {
      final nestedErr = err['error'] ?? err['description'] ?? err['message'];
      if (nestedErr is String && nestedErr.trim().isNotEmpty) {
        // Handle strings like: 400 - "{\"error\":\"No valid face images found.\"}"
        final jsonStart = nestedErr.indexOf('{');
        if (jsonStart != -1) {
          try {
            final parsed = jsonDecode(nestedErr.substring(jsonStart));
            if (parsed is Map) {
              final inner = parsed['error'] ?? parsed['message'] ?? parsed['detail'];
              if (inner is String && inner.trim().isNotEmpty) {
                return inner.trim();
              }
            }
          } catch (_) {}
        }
        return nestedErr.trim();
      }
    }

    // 3. Check top-level string fields
    for (final k in ['errorMessage', 'detail', 'message']) {
      final v = obj[k];
      if (v is String && v.trim().isNotEmpty) {
        return v.trim();
      }
    }

    // 4. Recurse into wrapped keys if present
    for (final k in ['json', 'body', 'data', 'result', 'payload']) {
      if (obj[k] != null) {
        final nested = _extractReadableErrorMessage(obj[k]);
        if (nested != null && nested.isNotEmpty) return nested;
      }
    }
    return null;
  }

  /// Helper to search for candidate key variations in a decoded Map
  static dynamic getField(dynamic obj, List<String> keys) {
    if (obj == null || obj is! Map) return null;
    final map = obj as Map<String, dynamic>;
    for (String k in keys) {
      if (map[k] != null && map[k] != "") {
        return map[k];
      }
      final lowerK = k.toLowerCase();
      for (String key in map.keys) {
        if (key.toLowerCase() == lowerK && map[key] != null && map[key] != "") {
          return map[key];
        }
      }
    }
    return null;
  }

  // ─────────────────────────────────────────────
  // 1. STUDENT AUTHENTICATION / LOGIN
  // ─────────────────────────────────────────────

  /// Authenticate student via backend / n8n webhook
  static Future<Map<String, dynamic>> loginStudent({
    required String emailOrRoll,
    required String password,
    required String deviceId,
  }) async {
    try {
      final webhookUrl =
          AppConfig.getResolvedUrl(AppConfig.n8nStudentLoginWebhook);
      final apiUrl =
          "${AppConfig.getResolvedUrl(AppConfig.apiBaseUrl)}/api/student/login";

      final body = jsonEncode({
        'identifier': emailOrRoll.trim(),
        'emailOrRoll': emailOrRoll.trim(),
        'rollNumber': emailOrRoll.trim(),
        'password': password.trim(),
        'deviceId': deviceId,
        'role': 'student',
      });

      http.Response? response;

      // Try n8n webhook first
      try {
        response = await http
            .post(
              Uri.parse(webhookUrl),
              headers: {'Content-Type': 'application/json'},
              body: body,
            )
            .timeout(_defaultTimeout);
      } catch (_) {
        // Fallback to REST API
        try {
          response = await http
              .post(
                Uri.parse(apiUrl),
                headers: {'Content-Type': 'application/json'},
                body: body,
              )
              .timeout(const Duration(seconds: 5));
        } catch (_) {}
      }

      if (response != null &&
          (response.statusCode == 200 || response.statusCode == 201)) {
        final decoded = unwrapPayload(jsonDecode(response.body));
        if (decoded is Map<String, dynamic>) {
          if (decoded['success'] == false || decoded['error'] != null) {
            return {
              'success': false,
              'message': decoded['message'] ??
                  decoded['error'] ??
                  'Invalid credentials.',
            };
          }
          final userMap = decoded['student'] ?? decoded['user'] ?? decoded;
          return {
            'success': true,
            'student': UserModel.fromJson(Map<String, dynamic>.from(userMap)),
          };
        }
      }

      if (response != null && response.statusCode == 401) {
        return {
          'success': false,
          'message':
              'Incorrect password or unverified account. Please try again.',
        };
      } else if (response != null && response.statusCode == 404) {
        return {
          'success': false,
          'message':
              'No student found with "$emailOrRoll". Please verify your roll number.',
        };
      }

      return {
        'success': false,
        'message':
            'Unable to connect to the server. Please check your internet connection.',
      };
    } catch (e) {
      return {
        'success': false,
        'message':
            'Unable to connect to the server. Please check your internet connection.',
      };
    }
  }

  // ─────────────────────────────────────────────
  // 2. FETCH APPLICABLE SESSIONS FOR STUDENT
  // ─────────────────────────────────────────────

  /// Fetch active and scheduled sessions applicable to the authenticated student
  static Future<List<AttendanceSessionModel>> fetchSessionsForStudent(
      UserModel student) async {
    try {
      final webhookUrl =
          AppConfig.getResolvedUrl(AppConfig.n8nStudentSessionsWebhook);
      final apiUrl =
          "${AppConfig.getResolvedUrl(AppConfig.apiBaseUrl)}/api/student/sessions";

      final body = jsonEncode({
        'studentId': student.studentId ?? student.id,
        'rollNumber': student.rollNumber ?? '',
        'year': student.year ?? '',
        'division': student.division ?? '',
        'department': student.department ?? student.course ?? '',
      });

      http.Response? response;
      try {
        response = await http
            .post(
              Uri.parse(webhookUrl),
              headers: {'Content-Type': 'application/json'},
              body: body,
            )
            .timeout(_defaultTimeout);
      } catch (_) {
        try {
          response = await http
              .post(
                Uri.parse(apiUrl),
                headers: {'Content-Type': 'application/json'},
                body: body,
              )
              .timeout(const Duration(seconds: 5));
        } catch (_) {}
      }

      if (response != null &&
          (response.statusCode == 200 || response.statusCode == 201)) {
        final decoded = unwrapPayload(jsonDecode(response.body));
        List rawList = [];
        if (decoded is List) {
          rawList = decoded;
        } else if (decoded is Map && decoded['sessions'] is List) {
          rawList = decoded['sessions'] as List;
        } else if (decoded is Map && decoded['data'] is List) {
          rawList = decoded['data'] as List;
        }

        return rawList
            .map((item) => AttendanceSessionModel.fromJson(
                Map<String, dynamic>.from(item as Map)))
            .toList();
      }
    } catch (e) {
      debugPrint('[ApiService] fetchSessionsForStudent error: $e');
    }
    return [];
  }

  // ─────────────────────────────────────────────
  // 3. FETCH ATTENDANCE RECORDS FOR STUDENT
  // ─────────────────────────────────────────────

  /// Fetch attendance history records for the authenticated student
  static Future<List<AttendanceRecordModel>> fetchRecordsForStudent(
      UserModel student) async {
    try {
      final webhookUrl =
          AppConfig.getResolvedUrl(AppConfig.n8nStudentAttendanceWebhook);
      final apiUrl =
          "${AppConfig.getResolvedUrl(AppConfig.apiBaseUrl)}/api/student/attendance";

      final body = jsonEncode({
        'studentId': student.studentId ?? student.id,
        'rollNumber': student.rollNumber ?? '',
      });

      http.Response? response;
      try {
        response = await http
            .post(
              Uri.parse(webhookUrl),
              headers: {'Content-Type': 'application/json'},
              body: body,
            )
            .timeout(_defaultTimeout);
      } catch (_) {
        try {
          response = await http
              .post(
                Uri.parse(apiUrl),
                headers: {'Content-Type': 'application/json'},
                body: body,
              )
              .timeout(const Duration(seconds: 5));
        } catch (_) {}
      }

      if (response != null &&
          (response.statusCode == 200 || response.statusCode == 201)) {
        final decoded = unwrapPayload(jsonDecode(response.body));
        List rawList = [];
        if (decoded is List) {
          rawList = decoded;
        } else if (decoded is Map && decoded['records'] is List) {
          rawList = decoded['records'] as List;
        } else if (decoded is Map && decoded['data'] is List) {
          rawList = decoded['data'] as List;
        }

        return rawList
            .map((item) => AttendanceRecordModel.fromJson(
                Map<String, dynamic>.from(item as Map)))
            .toList();
      }
    } catch (e) {
      debugPrint('[ApiService] fetchRecordsForStudent error: $e');
    }
    return [];
  }

  // ─────────────────────────────────────────────
  // 4. FETCH SUBJECTS FOR STUDENT
  // ─────────────────────────────────────────────

  /// Fetch enrolled subjects for student's department/year
  static Future<List<SubjectModel>> fetchSubjectsForStudent(
      {String? year, String? department}) async {
    try {
      final webhookUrl =
          AppConfig.getResolvedUrl(AppConfig.n8nStudentSubjectsWebhook);
      final apiUrl =
          "${AppConfig.getResolvedUrl(AppConfig.apiBaseUrl)}/api/student/subjects";

      final body = jsonEncode({
        'year': year ?? '',
        'department': department ?? '',
      });

      http.Response? response;
      try {
        response = await http
            .post(
              Uri.parse(webhookUrl),
              headers: {'Content-Type': 'application/json'},
              body: body,
            )
            .timeout(_defaultTimeout);
      } catch (_) {
        try {
          response = await http
              .post(
                Uri.parse(apiUrl),
                headers: {'Content-Type': 'application/json'},
                body: body,
              )
              .timeout(const Duration(seconds: 5));
        } catch (_) {}
      }

      if (response != null &&
          (response.statusCode == 200 || response.statusCode == 201)) {
        final decoded = unwrapPayload(jsonDecode(response.body));
        List rawList = [];
        if (decoded is List) {
          rawList = decoded;
        } else if (decoded is Map && decoded['subjects'] is List) {
          rawList = decoded['subjects'] as List;
        } else if (decoded is Map && decoded['data'] is List) {
          rawList = decoded['data'] as List;
        }

        return rawList
            .map((item) =>
                SubjectModel.fromJson(Map<String, dynamic>.from(item as Map)))
            .toList();
      }
    } catch (e) {
      debugPrint('[ApiService] fetchSubjectsForStudent error: $e');
    }
    return [];
  }

  // ─────────────────────────────────────────────
  // 5. FACE RECOGNITION & ATTENDANCE VERIFICATION
  // ─────────────────────────────────────────────

  /// Recognize Face for Attendance via n8n Webhook Endpoint
  static Future<Map<String, dynamic>> recognizeFaceForAttendance({
    File? imageFile,
    String? faceBase64,
    required String studentId,
    required String sessionId,
    required double latitude,
    required double longitude,
    String subjectId = '',
    String subjectName = '',
    String studentName = '',
    String roomNo = '',
    String rollNumber = '',
    bool deviceVerified = false,
    bool locationVerified = false,
    double distanceMeters = 0.0,
  }) async {
    final rawWebhook = AppConfig.n8nFaceRecognizeWebhook;
    final resolvedUrlString = AppConfig.getResolvedUrl(rawWebhook);
    final candidateUrls = <String>[
      rawWebhook,
      if (resolvedUrlString != rawWebhook) resolvedUrlString,
    ];

    for (final baseUrl in candidateUrls) {
      try {
        final uri = Uri.parse(baseUrl);
        final request = http.MultipartRequest('POST', uri);

        request.fields['studentId'] = studentId;
        request.fields['sessionId'] = sessionId;
        request.fields['latitude'] = latitude.toString();
        request.fields['longitude'] = longitude.toString();
        request.fields['subjectId'] = subjectId;
        request.fields['subjectName'] = subjectName;
        request.fields['studentName'] = studentName;
        request.fields['roomNo'] = roomNo;
        request.fields['rollNumber'] = rollNumber;
        request.fields['deviceVerified'] = deviceVerified.toString();
        request.fields['locationVerified'] = locationVerified.toString();
        request.fields['distanceMeters'] = distanceMeters.toString();

        if (imageFile != null && await imageFile.exists()) {
          final f1 = await http.MultipartFile.fromPath(
            'file',
            imageFile.path,
            filename: 'recognize.jpg',
          );
          final f2 = await http.MultipartFile.fromPath(
            'image',
            imageFile.path,
            filename: 'recognize.jpg',
          );
          request.files.add(f1);
          request.files.add(f2);
        } else if (faceBase64 != null && faceBase64.isNotEmpty) {
          final bytes = base64Decode(faceBase64);
          final f1 = http.MultipartFile.fromBytes('file', bytes, filename: 'recognize.jpg');
          final f2 = http.MultipartFile.fromBytes('image', bytes, filename: 'recognize.jpg');
          request.files.add(f1);
          request.files.add(f2);
        }

        final streamedResponse = await request.send().timeout(const Duration(seconds: 90));
        final responseBody = await streamedResponse.stream
            .bytesToString()
            .timeout(const Duration(seconds: 90));
        debugPrint('[ApiService] n8n attendance response (${streamedResponse.statusCode}): $responseBody');

        if (responseBody.trim().isEmpty) {
          return {
            'success': false,
            'status': 'error',
            'confidence': 0.0,
            'recognizedName': 'Error',
            'isRecognized': false,
            'message': 'Server returned an empty response. Please try again.',
          };
        }

        dynamic decoded;
        try {
          decoded = jsonDecode(responseBody);
        } catch (_) {
          decoded = {'message': responseBody};
        }

        final payload = unwrapPayload(decoded);
        final isOk = streamedResponse.statusCode == 200 || streamedResponse.statusCode == 201;

        final rawSuccess = payload is Map ? payload['success'] : null;
        final bool? explicitSuccess = rawSuccess is bool
            ? rawSuccess
            : (rawSuccess?.toString().toLowerCase() == 'true'
                ? true
                : (rawSuccess?.toString().toLowerCase() == 'false' ? false : null));

        final cleanErr = _extractReadableErrorMessage(decoded);
        final errLower = cleanErr?.toLowerCase() ?? '';
        final isUnknownStudent = cleanErr == 'Unknown Student' ||
            errLower.contains('unknown') ||
            errLower.contains('not found') ||
            errLower.contains('multiple faces');

        final hasError = !isOk ||
            explicitSuccess == false ||
            (explicitSuccess != true && (isUnknownStudent || (cleanErr != null && (errLower.contains('fail') || errLower.contains('error')))));

        final nameVal = getField(payload, ['studentName', 'name', 'student_name', 'user_name'])?.toString() ?? 'Recognized Student';
        final rollVal = getField(payload, ['rollNumber', 'roll_no', 'rollNo', 'roll', 'roll_number', 'student_roll', 'rollno'])?.toString() ?? '--';
        final confVal = getField(payload, ['faceConfidence', 'confidence', 'confidence_score', 'score', 'match_confidence', 'accuracy']);
        final attVal = getField(payload, ['status', 'attendance', 'attendance_status', 'state'])?.toString() ?? 'Present';

        double confidence = 95.0;
        if (confVal != null) {
          double? numVal = double.tryParse(confVal.toString());
          if (numVal != null) {
            confidence = numVal <= 1.0 ? numVal * 100.0 : numVal;
          }
        }

        if (hasError || explicitSuccess != true) {
          return {
            'success': false,
            'status': 'error',
            'confidence': 0.0,
            'recognizedName': nameVal,
            'rollNumber': rollVal,
            'isRecognized': false,
            'message': cleanErr ?? 'Attendance verification failed.',
            'raw': decoded,
          };
        }

        return {
          'success': true,
          'status': 'success',
          'confidence': confidence,
          'recognizedName': nameVal,
          'rollNumber': rollVal,
          'attendance': attVal,
          'recordId': getField(payload, ['_id', 'id', 'recordId'])?.toString(),
          'timestamp': getField(payload, ['timestamp'])?.toString(),
          'isRecognized': true,
          'raw': decoded,
        };
      } catch (e) {
        debugPrint('[ApiService] recognizeFaceForAttendance error on $baseUrl: $e');
      }
    }

    return {
      'success': false,
      'status': 'error',
      'confidence': 0.0,
      'recognizedName': 'Error',
      'isRecognized': false,
      'message': 'Unable to connect to the server. Please check your internet connection.',
    };
  }

  // ─────────────────────────────────────────────
  // 6. STUDENT REGISTRATION
  // ─────────────────────────────────────────────

  /// Register Student via n8n Webhook Endpoint
  static Future<Map<String, dynamic>> registerStudent({
    required Map<String, dynamic> studentDetails,
    required List<File> imageFiles,
    List<String>? faceBase64Images,
    required String deviceId,
    String? supabaseAccessToken,
  }) async {
    final rawWebhook = AppConfig.n8nFaceRegisterWebhook;
    final resolvedUrlString = AppConfig.getResolvedUrl(rawWebhook);

    // Try localhost first (works immediately on physical device with `adb reverse`),
    // then fall back to 10.0.2.2 (works on Android emulator).
    final candidateUrls = <String>[
      rawWebhook,
      if (resolvedUrlString != rawWebhook) resolvedUrlString,
    ];

    final name = studentDetails['name']?.toString() ?? '';
    final rollNo = studentDetails['rollNumber']?.toString() ??
        studentDetails['roll_no']?.toString() ??
        '';

    String lastError = 'Unable to connect to the server. Please check your internet connection.';

    for (final baseUrl in candidateUrls) {
      try {
        final uri = Uri.parse(baseUrl);
        final queryParams = Map<String, String>.from(uri.queryParameters);
        queryParams['name'] = name;
        queryParams['roll_no'] = rollNo;
        final targetUri = uri.replace(queryParameters: queryParams);

        debugPrint('[ApiService] Calling n8n register webhook: $targetUri');

        final request = http.MultipartRequest('POST', targetUri);
        if (supabaseAccessToken != null && supabaseAccessToken.isNotEmpty) {
          request.headers['Authorization'] = 'Bearer $supabaseAccessToken';
        }

        request.fields['name'] = name;
        request.fields['roll_no'] = rollNo;
        request.fields['deviceId'] = deviceId;
        request.fields['course'] = studentDetails['course']?.toString() ?? '';
        request.fields['year'] = studentDetails['year']?.toString() ?? '';
        request.fields['division'] = studentDetails['division']?.toString() ?? '';
        request.fields['department'] = studentDetails['department']?.toString() ?? '';

        if (imageFiles.isNotEmpty) {
          for (int i = 0; i < imageFiles.length; i++) {
            final file = imageFiles[i];
            if (await file.exists()) {
              final extension = file.path.split('.').last.toLowerCase();
              final multipartFile = await http.MultipartFile.fromPath(
                'files',
                file.path,
                filename: '${rollNo}_$i.$extension',
              );
              request.files.add(multipartFile);
            }
          }
        } else if (faceBase64Images != null && faceBase64Images.isNotEmpty) {
          for (int i = 0; i < faceBase64Images.length; i++) {
            final bytes = base64Decode(faceBase64Images[i]);
            final multipartFile = http.MultipartFile.fromBytes(
              'files',
              bytes,
              filename: '${rollNo}_$i.jpg',
            );
            request.files.add(multipartFile);
          }
        }

        final streamedResponse = await request.send().timeout(const Duration(seconds: 120));
        final responseBody = await streamedResponse.stream
            .bytesToString()
            .timeout(const Duration(seconds: 120));
        debugPrint('[ApiService] n8n register response (${streamedResponse.statusCode}): $responseBody');

        // Reject empty body (e.g. if n8n Webhook responded immediately before FastAPI finished)
        if (responseBody.trim().isEmpty) {
          return {
            'success': false,
            'statusCode': 400,
            'message':
                'Server returned an empty response. Ensure n8n waits for the FastAPI /register result before responding.',
          };
        }

        dynamic decoded;
        try {
          decoded = jsonDecode(responseBody);
        } catch (_) {
          decoded = {'message': responseBody};
        }

        final payload = unwrapPayload(decoded);
        final isHttpOk = streamedResponse.statusCode == 200 || streamedResponse.statusCode == 201;

        final rawStatusCode = getField(payload, ['status_code', 'statusCode']) ??
            (payload is Map && payload['details'] is Map ? payload['details']['httpCode'] : null) ??
            (payload is Map && payload['error'] is Map ? payload['error']['status'] : null);
        final int? payloadStatusCode = rawStatusCode is int
            ? rawStatusCode
            : int.tryParse(rawStatusCode?.toString() ?? '');

        final cleanErr = _extractReadableErrorMessage(decoded);
        final msgVal = payload is Map
            ? (payload['message'] is String ? payload['message'] as String : null) ??
                (payload['status'] is String ? payload['status'] as String : null)
            : null;

        final hasExplicitError = payload is Map &&
            (payload['success'] == false ||
                payload['status'] == 'error' ||
                payload['error'] != null ||
                (payloadStatusCode != null && payloadStatusCode >= 400));

        final hasSuccessConfirmation = (payloadStatusCode == 200 || payloadStatusCode == 201) ||
            (payload is Map && payload['success'] == true) ||
            (msgVal != null && msgVal.trim().isNotEmpty);

        if (isHttpOk && !hasExplicitError && hasSuccessConfirmation) {
          return {
            'success': true,
            'statusCode': payloadStatusCode ?? streamedResponse.statusCode,
            'message': msgVal ?? 'Student Registered Successfully',
            'data': decoded,
          };
        }

        return {
          'success': false,
          'statusCode': payloadStatusCode ?? streamedResponse.statusCode,
          'message': cleanErr ??
              'Registration rejected by AI server (${payloadStatusCode ?? streamedResponse.statusCode}).',
          'data': decoded,
        };
      } catch (e) {
        debugPrint('[ApiService] registerStudent error on $baseUrl: $e');
        lastError = 'Unable to connect to n8n webhook ($baseUrl): $e';
      }
    }

    return {
      'success': false,
      'message': lastError,
    };
  }

  // ─────────────────────────────────────────────
  // 7. AI ASSISTANT CHAT
  // ─────────────────────────────────────────────

  /// AI Assistant Chat webhook call with authenticated student/faculty context
  static Future<Map<String, dynamic>> sendAiChatMessage({
    required String query,
    required String studentId,
    String role = 'student',
    String chatSessionId = '',
  }) async {
    final rawWebhook = AppConfig.n8nAiChatWebhook;
    final resolvedUrlString = AppConfig.getResolvedUrl(rawWebhook);
    final candidateUrls = <String>[
      rawWebhook,
      if (resolvedUrlString != rawWebhook) resolvedUrlString,
    ];

    final effectiveSessionId =
        chatSessionId.isNotEmpty ? chatSessionId : 'chat_$studentId';

    final payload = jsonEncode({
      'message': query,
      'userId': studentId,
      'role': role,
      'chatSessionId': effectiveSessionId,
    });

    for (final baseUrl in candidateUrls) {
      try {
        final url = Uri.parse(baseUrl);
        debugPrint('[ApiService] Calling n8n ai_chat webhook: $url');

        final headers = <String, String>{
          'Content-Type': 'application/json',
          if (AppConfig.n8nApiKey.isNotEmpty) 'X-API-Key': AppConfig.n8nApiKey,
        };

        final response = await http
            .post(
              url,
              headers: headers,
              body: payload,
            )
            .timeout(const Duration(seconds: 60));

        debugPrint('[ApiService] n8n ai_chat response (${response.statusCode}): ${response.body}');

        if (response.statusCode == 200 || response.statusCode == 201) {
          if (response.body.trim().isEmpty) {
            return {'reply': null};
          }
          dynamic decodedJson;
          try {
            decodedJson = jsonDecode(response.body);
          } catch (_) {
            return {'reply': response.body.trim()};
          }

          final decoded = unwrapPayload(decodedJson);
          if (decoded is Map<String, dynamic>) {
            if (decoded['success'] == false) {
              final err = _extractReadableErrorMessage(decodedJson);
              return {'reply': err ?? 'Unable to process your request.'};
            }
            final rawReply = decoded['reply'] ??
                decoded['output'] ??
                decoded['message'] ??
                decoded['response'] ??
                decoded['text'];
            if (rawReply != null) {
              String replyStr = rawReply.toString().trim();
              // Unquote if JSON.stringify produced a quoted string
              if (replyStr.startsWith('"') && replyStr.endsWith('"') && replyStr.length >= 2) {
                try {
                  final unquoted = jsonDecode(replyStr);
                  if (unquoted is String) replyStr = unquoted;
                } catch (_) {}
              }
              return {'reply': replyStr};
            }
          } else if (decoded is String && decoded.trim().isNotEmpty) {
            return {'reply': decoded.trim()};
          }
        }
      } catch (e) {
        debugPrint('[ApiService] sendAiChatMessage error on $baseUrl: $e');
      }
    }

    return {'reply': null};
  }
}
