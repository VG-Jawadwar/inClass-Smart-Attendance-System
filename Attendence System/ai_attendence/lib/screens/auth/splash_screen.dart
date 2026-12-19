import 'dart:async';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../config/app_config.dart';
import '../../config/app_theme.dart';
import '../../providers/auth_provider.dart';
import '../../models/user_model.dart';
import '../../services/storage_service.dart';
import '../../services/device_binding_service.dart';
import '../../widgets/daydream_widgets.dart';
import 'welcome_screen.dart';
import '../student/student_dashboard.dart';
import '../faculty/faculty_dashboard.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late AnimationController _animController;
  late Animation<double> _fadeAnim;
  late Animation<double> _scaleAnim;
  String _statusText = "Initializing...";

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    );
    _fadeAnim = CurvedAnimation(
      parent: _animController,
      curve: const Interval(0.0, 0.7, curve: Curves.easeIn),
    );
    _scaleAnim = Tween<double>(begin: 0.88, end: 1.0).animate(
      CurvedAnimation(
        parent: _animController,
        curve: const Interval(0.0, 0.7, curve: Curves.easeOutCubic),
      ),
    );
    _animController.forward();

    _initApp();
  }

  Future<void> _initApp() async {
    final stopwatch = Stopwatch()..start();

    final currentDeviceId = await DeviceBindingService.getDeviceId();
    debugPrint('==================================================');
    debugPrint('[APP STARTUP] CURRENT DEVICE ID: $currentDeviceId');
    debugPrint('==================================================');

    if (mounted) {
      setState(() {
        _statusText = "Checking saved session...";
      });
    }

    final savedUser = await StorageService.getUser();
    final isLoggedIn = await StorageService.isLoggedIn();

    debugPrint('[SplashScreen] SharedPreferences Auto-Login Check:');
    debugPrint('  - isLoggedIn: $isLoggedIn');
    debugPrint('  - savedUser: ${savedUser?.name} (${savedUser?.rollNumber ?? savedUser?.id}) [Role: ${savedUser?.role}]');

    if (!mounted) return;
    final auth = Provider.of<AuthProvider>(context, listen: false);

    if (isLoggedIn && savedUser != null) {
      auth.setCurrentUser(savedUser);
      if (mounted) {
        setState(() {
          _statusText = "Welcome back, ${savedUser.name.split(' ').first}";
        });
      }
    } else {
      if (mounted) {
        setState(() {
          _statusText = "Ready";
        });
      }
    }

    final elapsed = stopwatch.elapsedMilliseconds;
    if (elapsed < 1500) {
      await Future.delayed(Duration(milliseconds: 1500 - elapsed));
    }

    if (!mounted) return;

    if (auth.isLoggedIn && auth.currentUser != null) {
      debugPrint('[SplashScreen] Auto-login active -> Navigating directly to Dashboard');
      if (auth.currentUser!.role == UserRole.faculty) {
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(builder: (_) => const FacultyDashboard()),
        );
      } else {
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(builder: (_) => const StudentDashboard()),
        );
      }
    } else {
      debugPrint('[SplashScreen] No active saved session -> Navigating to WelcomeScreen');
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (_) => const WelcomeScreen()),
      );
    }
  }

  @override
  void dispose() {
    _animController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final dark = AppTheme.isDark(context);

    return DaydreamBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
          child: FadeTransition(
            opacity: _fadeAnim,
            child: Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppTheme.gutter),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Spacer(),

                    // Frosted Pebble Brand Emblem
                    ScaleTransition(
                      scale: _scaleAnim,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(AppTheme.radiusXl),
                        child: BackdropFilter(
                          filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
                          child: Container(
                            width: 116,
                            height: 116,
                            padding: const EdgeInsets.all(14),
                            decoration: AppTheme.glassDecoration(
                              context,
                              borderRadius: AppTheme.radiusXl,
                              opacity: 0.55,
                            ),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(AppTheme.radiusLg),
                              child: Transform.scale(
                                scale: 1.28,
                                child: Image.asset(
                                  'assets/logo_without_name.png',
                                  fit: BoxFit.cover,
                                  errorBuilder: (_, __, ___) => Container(
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(AppTheme.radiusLg),
                                      gradient: const LinearGradient(
                                        begin: Alignment.topLeft,
                                        end: Alignment.bottomRight,
                                        colors: [Color(0xFF8496E6), Color(0xFFB3BEF0)],
                                      ),
                                      boxShadow: AppTheme.shadowPrimaryCta(dark),
                                    ),
                                    child: const Icon(
                                      Icons.face_retouching_natural_rounded,
                                      size: 46,
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),

                    const SizedBox(height: 32),

                    Text(
                      "CAMPUS BIOMETRICS",
                      style: AppTheme.labelUppercase(context),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      AppConfig.appName,
                      textAlign: TextAlign.center,
                      style: AppTheme.displayLg(context),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      AppConfig.appTagline,
                      textAlign: TextAlign.center,
                      style: AppTheme.bodyMd(
                        context,
                        color: AppTheme.getTextSecondary(context),
                      ),
                    ),

                    const SizedBox(height: 20),

                    // Soft Glass Chip
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                      decoration: BoxDecoration(
                        color: dark
                            ? Colors.white.withOpacity(0.08)
                            : Colors.white.withOpacity(0.45),
                        borderRadius: BorderRadius.circular(AppTheme.radiusPill),
                        border: Border.all(color: AppTheme.getBorder(context)),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.auto_awesome_outlined,
                            size: 14,
                            color: AppTheme.primary,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            "INSIGHTFACE • GPS VERIFICATION",
                            style: AppTheme.labelUppercase(
                              context,
                              color: AppTheme.primary,
                            ).copyWith(fontSize: 9.5),
                          ),
                        ],
                      ),
                    ),

                    const Spacer(),

                    Column(
                      children: [
                        const SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.0,
                            valueColor: AlwaysStoppedAnimation<Color>(AppTheme.primary),
                          ),
                        ),
                        const SizedBox(height: 14),
                        Text(
                          _statusText,
                          style: AppTheme.bodySm(context),
                        ),
                      ],
                    ),

                    const SizedBox(height: 36),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
