import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../config/app_theme.dart';
import '../../providers/auth_provider.dart';
import '../../widgets/custom_button.dart';
import '../../widgets/custom_card.dart';
import '../../widgets/daydream_widgets.dart';
import '../student/student_dashboard.dart';
import '../../services/device_binding_service.dart';

class StudentLoginScreen extends StatefulWidget {
  const StudentLoginScreen({super.key});

  @override
  State<StudentLoginScreen> createState() => _StudentLoginScreenState();
}

class _StudentLoginScreenState extends State<StudentLoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  bool _obscurePassword = true;

  static final RegExp _emailRegex = RegExp(
    r'^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}$',
  );

  @override
  void dispose() {
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    super.dispose();
  }

  void _onSignIn() async {
    final currentDeviceId = await DeviceBindingService.getDeviceId();
    debugPrint('==================================================');
    debugPrint('[APP STARTUP] CURRENT DEVICE ID: $currentDeviceId');
    debugPrint('==================================================');

    if (!mounted) return;
    if (_formKey.currentState!.validate()) {
      final auth = Provider.of<AuthProvider>(context, listen: false);
      final success = await auth.loginStudent(
        email: _emailCtrl.text.trim(),
        password: _passwordCtrl.text.trim(),
      );
      if (success && mounted) {
        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute(builder: (_) => const StudentDashboard()),
          (route) => false,
        );
      } else if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(auth.loginError ??
                'Login failed. Please check your credentials.'),
            backgroundColor: AppTheme.error,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = Provider.of<AuthProvider>(context);

    return DaydreamBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: Column(
          children: [
            const DaydreamTopBar(
              eyebrow: "Student Portal",
              title: "Sign In",
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(AppTheme.gutter),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const SizedBox(height: 8),
                      const Center(
                        child: CategoryGradientCircle(
                          icon: Icons.school_outlined,
                          size: 64,
                        ),
                      ),
                      const SizedBox(height: 20),
                      const EyebrowHeadline(
                        eyebrow: "Academic Access",
                        title: "Welcome Back",
                        alignment: CrossAxisAlignment.center,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        "Sign in with your registered college email ID to view sessions and attendance.",
                        textAlign: TextAlign.center,
                        style: AppTheme.bodyMd(
                          context,
                          color: AppTheme.getTextSecondary(context),
                        ),
                      ),
                      const SizedBox(height: 28),

                      CustomCard(
                        padding: const EdgeInsets.all(AppTheme.cardPadding),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              "COLLEGE EMAIL ID",
                              style: AppTheme.labelUppercase(context),
                            ),
                            const SizedBox(height: 8),
                            TextFormField(
                              controller: _emailCtrl,
                              keyboardType: TextInputType.emailAddress,
                              autofillHints: const [AutofillHints.email],
                              style: AppTheme.bodyMd(context),
                              decoration: const InputDecoration(
                                hintText: "e.g. student@college.edu",
                                prefixIcon: Icon(Icons.email_outlined, size: 20),
                              ),
                              validator: (val) {
                                final trimmed = val?.trim() ?? '';
                                if (trimmed.isEmpty) {
                                  return "Please enter your Email ID";
                                }
                                if (!_emailRegex.hasMatch(trimmed)) {
                                  return "Please enter a valid email address";
                                }
                                return null;
                              },
                            ),
                            const SizedBox(height: 20),
                            Text(
                              "PASSWORD",
                              style: AppTheme.labelUppercase(context),
                            ),
                            const SizedBox(height: 8),
                            TextFormField(
                              controller: _passwordCtrl,
                              obscureText: _obscurePassword,
                              style: AppTheme.bodyMd(context),
                              decoration: InputDecoration(
                                hintText: "Enter your password",
                                prefixIcon: const Icon(Icons.lock_outline_rounded, size: 20),
                                suffixIcon: IconButton(
                                  icon: Icon(
                                    _obscurePassword
                                        ? Icons.visibility_outlined
                                        : Icons.visibility_off_outlined,
                                    size: 20,
                                    color: AppTheme.getTextSecondary(context),
                                  ),
                                  onPressed: () {
                                    setState(() {
                                      _obscurePassword = !_obscurePassword;
                                    });
                                  },
                                ),
                              ),
                              validator: (val) {
                                if (val == null || val.trim().isEmpty) {
                                  return "Please enter your password";
                                }
                                return null;
                              },
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 28),

                      CustomButton(
                        text: "Sign In",
                        isLoading: auth.isLoading,
                        icon: Icons.login_rounded,
                        onPressed: _onSignIn,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
