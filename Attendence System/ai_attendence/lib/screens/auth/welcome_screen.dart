import 'dart:ui';
import 'package:flutter/material.dart';
import '../../config/app_config.dart';
import '../../config/app_theme.dart';
import '../../widgets/custom_button.dart';
import '../../widgets/custom_card.dart';
import '../../widgets/daydream_widgets.dart';
import 'terms_conditions_screen.dart';
import 'student_login_screen.dart';
import 'faculty_login_screen.dart';

class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});

  void _showSignInRoleSelector(BuildContext context) {
    final dark = AppTheme.isDark(context);

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) {
        return ClipRRect(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(AppTheme.radiusXl)),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 28, sigmaY: 28),
            child: Container(
              decoration: BoxDecoration(
                color: dark
                    ? AppTheme.surfaceDark.withOpacity(0.88)
                    : Colors.white.withOpacity(0.82),
                borderRadius: const BorderRadius.vertical(top: Radius.circular(AppTheme.radiusXl)),
                border: Border.all(color: AppTheme.getBorder(ctx)),
                boxShadow: AppTheme.shadowFloatingChrome(dark),
              ),
              child: SafeArea(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Center(
                        child: Container(
                          width: 44,
                          height: 4,
                          decoration: BoxDecoration(
                            color: AppTheme.getTextMuted(ctx).withOpacity(0.45),
                            borderRadius: BorderRadius.circular(AppTheme.radiusPill),
                          ),
                        ),
                      ),
                      const SizedBox(height: 22),

                      const EyebrowHeadline(
                        eyebrow: "Portal Access",
                        title: "Select Role",
                      ),
                      const SizedBox(height: 6),
                      Text(
                        "Sign in to your registered academic account",
                        style: AppTheme.bodySm(ctx),
                      ),
                      const SizedBox(height: 24),

                      // Student Portal Tile
                      CustomCard(
                        borderRadius: AppTheme.radiusLg,
                        padding: const EdgeInsets.all(18),
                        onTap: () {
                          Navigator.pop(ctx);
                          Navigator.push(
                            context,
                            MaterialPageRoute(builder: (_) => const StudentLoginScreen()),
                          );
                        },
                        child: Row(
                          children: [
                            const CategoryGradientCircle(
                              icon: Icons.school_outlined,
                              colors: [Color(0xFFA2B1EC), Color(0xFF8496E6)],
                              size: 48,
                            ),
                            const SizedBox(width: 16),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text("Student Portal", style: AppTheme.labelMd(ctx).copyWith(fontSize: 15)),
                                  const SizedBox(height: 3),
                                  Text(
                                    "Attendance, live sessions & AI queries",
                                    style: AppTheme.bodySm(ctx),
                                  ),
                                ],
                              ),
                            ),
                            const GlassIconButton(
                              icon: Icons.chevron_right_rounded,
                              size: 36,
                              iconColor: AppTheme.primary,
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 14),

                      // Faculty Portal Tile
                      CustomCard(
                        borderRadius: AppTheme.radiusLg,
                        padding: const EdgeInsets.all(18),
                        onTap: () {
                          Navigator.pop(ctx);
                          Navigator.push(
                            context,
                            MaterialPageRoute(builder: (_) => const FacultyLoginScreen()),
                          );
                        },
                        child: Row(
                          children: [
                            const CategoryGradientCircle(
                              icon: Icons.supervisor_account_outlined,
                              colors: [Color(0xFFC4B6E8), Color(0xFF8496E6)],
                              size: 48,
                            ),
                            const SizedBox(width: 16),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text("Faculty Portal", style: AppTheme.labelMd(ctx).copyWith(fontSize: 15)),
                                  const SizedBox(height: 3),
                                  Text(
                                    "Create sessions, live monitor & reports",
                                    style: AppTheme.bodySm(ctx),
                                  ),
                                ],
                              ),
                            ),
                            const GlassIconButton(
                              icon: Icons.chevron_right_rounded,
                              size: 36,
                              iconColor: AppTheme.primary,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final dark = AppTheme.isDark(context);

    return DaydreamBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(AppTheme.gutter),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const SizedBox(height: 12),

                // Top Hero Card
                Column(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(AppTheme.radiusXl),
                      child: BackdropFilter(
                        filter: ImageFilter.blur(sigmaX: 22, sigmaY: 22),
                        child: Container(
                          width: 108,
                          height: 108,
                          padding: const EdgeInsets.all(12),
                          decoration: AppTheme.glassDecoration(
                            context,
                            borderRadius: AppTheme.radiusXl,
                            opacity: 0.50,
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
                                    size: 44,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),

                    const SizedBox(height: 28),

                    Text(
                      "SMART CAMPUS ATTENDANCE",
                      style: AppTheme.labelUppercase(context),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      "Welcome to\n${AppConfig.appName}",
                      textAlign: TextAlign.center,
                      style: AppTheme.displayLg(context),
                    ),
                    const SizedBox(height: 14),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12.0),
                      child: Text(
                        "Seamless biometric verification, dynamic classroom geo-fencing, and intelligent attendance insights.",
                        textAlign: TextAlign.center,
                        style: AppTheme.bodyMd(
                          context,
                          color: AppTheme.getTextSecondary(context),
                        ),
                      ),
                    ),

                    const SizedBox(height: 26),

                    Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      alignment: WrapAlignment.center,
                      children: const [
                        _FeatureGlassPill(
                          icon: Icons.face_outlined,
                          label: "InsightFace AI",
                        ),
                        _FeatureGlassPill(
                          icon: Icons.location_on_outlined,
                          label: "Geo-Fence",
                        ),
                        _FeatureGlassPill(
                          icon: Icons.shield_outlined,
                          label: "Device Bound",
                        ),
                      ],
                    ),
                  ],
                ),

                // Bottom Action Glass Card
                CustomCard(
                  padding: const EdgeInsets.all(AppTheme.cardPadding),
                  child: Column(
                    children: [
                      CustomButton(
                        text: "Sign In",
                        icon: Icons.login_rounded,
                        onPressed: () => _showSignInRoleSelector(context),
                      ),
                      const SizedBox(height: 14),
                      CustomButton(
                        text: "Create Account",
                        isSecondary: true,
                        icon: Icons.person_add_alt_1_outlined,
                        onPressed: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(builder: (_) => const TermsConditionsScreen()),
                          );
                        },
                      ),
                      const SizedBox(height: 18),
                      GestureDetector(
                        onTap: () => _showSignInRoleSelector(context),
                        child: Text.rich(
                          TextSpan(
                            style: AppTheme.bodySm(context),
                            children: [
                              const TextSpan(text: "Already registered? "),
                              TextSpan(
                                text: "Sign In",
                                style: AppTheme.labelMd(context, color: AppTheme.primary),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _FeatureGlassPill extends StatelessWidget {
  final IconData icon;
  final String label;

  const _FeatureGlassPill({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    final dark = AppTheme.isDark(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: dark
            ? Colors.white.withOpacity(0.08)
            : Colors.white.withOpacity(0.45),
        borderRadius: BorderRadius.circular(AppTheme.radiusPill),
        border: Border.all(color: AppTheme.getBorder(context)),
        boxShadow: AppTheme.shadowMicro(dark),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: AppTheme.primary),
          const SizedBox(width: 6),
          Text(
            label,
            style: AppTheme.bodySm(context, color: AppTheme.getTextPrimary(context))
                .copyWith(fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }
}
