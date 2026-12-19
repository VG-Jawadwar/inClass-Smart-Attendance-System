import 'package:flutter/foundation.dart';
import 'env_config.dart';

class AppConfig {
  static const String appName = "inClass";
  static const String agentName = "Koko";
  static const String appTagline = "Smart. Secure. Simple Attendance.";
  static const String collegeName =
      "Pimpri Chinchwad College of Engineering and Research, Pune.";
  static const String appVersion = "1.0.0";

  static const List<String> departments = [
    "Computer Engineering",
    "Information Technology",
    "AI & Data Science",
    "Electronics & Telecommunication",
    "Mechanical Engineering",
    "Civil Engineering",
    "Electrical Engineering",
    "Chemical Engineering",
    "Instrumentation Engineering",
  ];

  // Compile-time overrides (--dart-define / --dart-define-from-file=.env)
  static const String _envApiBaseUrl = String.fromEnvironment('API_BASE_URL');
  static const String _envFaceRegisterWebhook =
      String.fromEnvironment('N8N_FACE_REGISTER_WEBHOOK');
  static const String _envFaceRecognizeWebhook =
      String.fromEnvironment('N8N_FACE_RECOGNIZE_WEBHOOK');
  static const String _envAiChatWebhook =
      String.fromEnvironment('N8N_AI_CHAT_WEBHOOK');
  static const String _envStudentLoginWebhook =
      String.fromEnvironment('N8N_STUDENT_LOGIN_WEBHOOK');
  static const String _envStudentSessionsWebhook =
      String.fromEnvironment('N8N_STUDENT_SESSIONS_WEBHOOK');
  static const String _envStudentAttendanceWebhook =
      String.fromEnvironment('N8N_STUDENT_ATTENDANCE_WEBHOOK');
  static const String _envStudentSubjectsWebhook =
      String.fromEnvironment('N8N_STUDENT_SUBJECTS_WEBHOOK');
  static const String _envMongoDbUri = String.fromEnvironment('MONGODB_URI');
  static const String _envMongoDbName =
      String.fromEnvironment('MONGODB_DB_NAME');
  static const String _envN8nApiKey = String.fromEnvironment('N8N_API_KEY');
  static const String _envSupabaseUrl = String.fromEnvironment('SUPABASE_URL');
  static const String _envSupabasePublishableKey =
      String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY');

  // Backend API Configuration (loaded from .env / --dart-define)
  static String get apiBaseUrl =>
      EnvConfig.get('API_BASE_URL', dartDefine: _envApiBaseUrl);

  // n8n Webhook URLs for Face & AI Workflows
  static String get n8nFaceRegisterWebhook => EnvConfig.get(
        'N8N_FACE_REGISTER_WEBHOOK',
        dartDefine: _envFaceRegisterWebhook,
      );

  static String get n8nFaceRecognizeWebhook => EnvConfig.get(
        'N8N_FACE_RECOGNIZE_WEBHOOK',
        dartDefine: _envFaceRecognizeWebhook,
      );

  static String get n8nAiChatWebhook => EnvConfig.get(
        'N8N_AI_CHAT_WEBHOOK',
        dartDefine: _envAiChatWebhook,
      );

  // Configurable Webhook / API Endpoints for Data Workflows
  static String get n8nStudentLoginWebhook => EnvConfig.get(
        'N8N_STUDENT_LOGIN_WEBHOOK',
        dartDefine: _envStudentLoginWebhook,
      );

  static String get n8nStudentSessionsWebhook => EnvConfig.get(
        'N8N_STUDENT_SESSIONS_WEBHOOK',
        dartDefine: _envStudentSessionsWebhook,
      );

  static String get n8nStudentAttendanceWebhook => EnvConfig.get(
        'N8N_STUDENT_ATTENDANCE_WEBHOOK',
        dartDefine: _envStudentAttendanceWebhook,
      );

  static String get n8nStudentSubjectsWebhook => EnvConfig.get(
        'N8N_STUDENT_SUBJECTS_WEBHOOK',
        dartDefine: _envStudentSubjectsWebhook,
      );

  static String get n8nApiKey =>
      EnvConfig.get('N8N_API_KEY', dartDefine: _envN8nApiKey);

  // Supabase Auth Configuration (loaded from .env / --dart-define)
  static String get supabaseUrl =>
      EnvConfig.get('SUPABASE_URL', dartDefine: _envSupabaseUrl);

  static String get supabasePublishableKey => EnvConfig.get(
        'SUPABASE_PUBLISHABLE_KEY',
        dartDefine: _envSupabasePublishableKey,
      );

  /// Resolves localhost/127.0.0.1 to 10.0.2.2 when running on Android emulator
  static String getResolvedUrl(String rawUrl) {
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      return rawUrl
          .replaceAll('localhost', '10.0.2.2')
          .replaceAll('127.0.0.1', '10.0.2.2');
    }
    return rawUrl;
  }

  // MongoDB Atlas Database Configuration (loaded from .env / --dart-define)
  static String get mongoDbUri =>
      EnvConfig.get('MONGODB_URI', dartDefine: _envMongoDbUri);

  static String get mongoDbName {
    final name = EnvConfig.get('MONGODB_DB_NAME', dartDefine: _envMongoDbName);
    return name.isNotEmpty ? name : 'attendance_db';
  }

  // Attendance Verification Configuration
  static const double defaultAllowedRadiusMeters = 100.0;
  static const double minimumRecognitionConfidence =
      85.0; // 85% face match confidence
  static const double acceptableGpsAccuracyMeters =
      50.0; // Max allowed GPS inaccuracy
}
