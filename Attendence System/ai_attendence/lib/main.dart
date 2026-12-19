import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'config/app_config.dart';
import 'config/app_theme.dart';
import 'config/env_config.dart';
import 'providers/auth_provider.dart';
import 'providers/attendance_provider.dart';
import 'providers/ai_chat_provider.dart';
import 'providers/theme_provider.dart';
import 'screens/auth/splash_screen.dart';
import 'widgets/daydream_animations.dart';

import 'services/mongodb_service.dart';
import 'services/device_binding_service.dart';

void main() {
  runZonedGuarded(() async {
    WidgetsFlutterBinding.ensureInitialized();
    await EnvConfig.load();

    // Initialize Supabase gracefully (missing/dummy .env values will not crash startup)
    final supabaseUrl =
        (dotenv.isInitialized ? dotenv.env['SUPABASE_URL'] : null)?.trim() ??
            AppConfig.supabaseUrl.trim();
    final supabaseKey = (dotenv.isInitialized
                ? dotenv.env['SUPABASE_PUBLISHABLE_KEY']
                : null)
            ?.trim() ??
        AppConfig.supabasePublishableKey.trim();

    final hasValidSupabaseConfig = supabaseUrl.isNotEmpty &&
        supabaseKey.isNotEmpty &&
        !supabaseUrl.contains('YOUR_PROJECT_REF') &&
        !supabaseKey.contains('YOUR_KEY_HERE') &&
        supabaseUrl.startsWith('https://');

    if (hasValidSupabaseConfig) {
      try {
        await Supabase.initialize(
          url: supabaseUrl,
          anonKey: supabaseKey,
        );
        debugPrint('[Supabase] Initialized successfully.');
      } catch (e) {
        debugPrint('[Supabase] Initialization skipped/failed: $e');
      }
    } else {
      debugPrint(
        '[Supabase] Placeholder or missing SUPABASE_URL / SUPABASE_PUBLISHABLE_KEY in .env; skipping init.',
      );
    }

    // Warm up MongoDB persistent connection
    MongoDbService.connect().catchError((e) {
      debugPrint('[MongoDB] Startup connect error: $e');
      return false;
    });

    // Display the current device ID on application startup
    final currentDeviceId = await DeviceBindingService.getDeviceId();
    debugPrint('==================================================');
    debugPrint('[APP STARTUP] CURRENT DEVICE ID: $currentDeviceId');
    debugPrint('==================================================');

    runApp(const AiAttendanceApp());
  }, (error, stack) {
    final err = error.toString();
    if (err.contains('MongoDB ConnectionException') ||
        err.contains('SocketException') ||
        err.contains('Software caused connection abort') ||
        err.contains('No master connection')) {
      debugPrint('[MongoDB Sentinel] Caught background socket abort. Auto-reconnecting...');
      MongoDbService.ensureActiveConnection();
    } else {
      debugPrint('[App Unhandled Error] $error');
    }
  });
}

class AiAttendanceApp extends StatefulWidget {
  const AiAttendanceApp({super.key});

  @override
  State<AiAttendanceApp> createState() => _AiAttendanceAppState();
}

class _AiAttendanceAppState extends State<AiAttendanceApp> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      // Re-establish MongoDB connection immediately when user returns to app
      debugPrint('[App Lifecycle] App resumed. Verifying MongoDB connection...');
      MongoDbService.ensureActiveConnection();
    }
  }

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => ThemeProvider()),
        ChangeNotifierProvider(create: (_) => AuthProvider()),
        ChangeNotifierProvider(create: (_) => AttendanceProvider()),
        ChangeNotifierProvider(create: (_) => AiChatProvider()),
      ],
      child: Consumer<ThemeProvider>(
        builder: (context, themeProvider, _) {
          const transitionsTheme = PageTransitionsTheme(
            builders: {
              TargetPlatform.android: DaydreamPageTransitionsBuilder(),
              TargetPlatform.iOS: DaydreamPageTransitionsBuilder(),
              TargetPlatform.windows: DaydreamPageTransitionsBuilder(),
              TargetPlatform.macOS: DaydreamPageTransitionsBuilder(),
              TargetPlatform.linux: DaydreamPageTransitionsBuilder(),
            },
          );
          return MaterialApp(
            title: AppConfig.appName,
            debugShowCheckedModeBanner: false,
            scrollBehavior: const StretchyScrollBehavior(),
            theme: AppTheme.lightTheme.copyWith(
              pageTransitionsTheme: transitionsTheme,
            ),
            darkTheme: AppTheme.darkTheme.copyWith(
              pageTransitionsTheme: transitionsTheme,
            ),
            themeMode: themeProvider.themeMode,
            home: const SplashScreen(),
          );
        },
      ),
    );
  }
}
