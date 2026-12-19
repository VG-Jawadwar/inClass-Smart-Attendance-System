import 'package:flutter/material.dart';
import '../../config/app_theme.dart';
import '../../widgets/custom_card.dart';
import '../../widgets/daydream_widgets.dart';
import '../registration/student_registration_flow.dart';
import '../registration/faculty_registration_screen.dart';

class UserTypeScreen extends StatelessWidget {
  const UserTypeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return DaydreamBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: Column(
          children: [
            const DaydreamTopBar(
              eyebrow: "Onboarding",
              title: "Choose Role",
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(AppTheme.gutter),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const EyebrowHeadline(
                      eyebrow: "Account Setup",
                      title: "Select Your Role",
                    ),
                    const SizedBox(height: 8),
                    Text(
                      "Pick how you participate on campus to begin your tailored registration flow.",
                      style: AppTheme.bodyMd(
                        context,
                        color: AppTheme.getTextSecondary(context),
                      ),
                    ),
                    const SizedBox(height: 28),

                    // STUDENT CARD
                    CustomCard(
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(builder: (_) => const StudentRegistrationFlow()),
                        );
                      },
                      child: Row(
                        children: [
                          const CategoryGradientCircle(
                            icon: Icons.school_outlined,
                            colors: [Color(0xFFA2B1EC), Color(0xFF8496E6)],
                            size: 56,
                          ),
                          const SizedBox(width: 18),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Text(
                                      "STUDENT",
                                      style: AppTheme.labelUppercase(
                                        context,
                                        color: AppTheme.primary,
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                      decoration: BoxDecoration(
                                        color: AppTheme.primary.withOpacity(0.12),
                                        borderRadius: BorderRadius.circular(AppTheme.radiusPill),
                                      ),
                                      child: Text(
                                        "Biometrics",
                                        style: AppTheme.captionStyle(context, color: AppTheme.primary)
                                            .copyWith(fontSize: 10),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  "Student Account",
                                  style: AppTheme.headlineMd(context),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  "Register facial angles, mark class sessions, and track your attendance insights.",
                                  style: AppTheme.bodySm(context),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          const GlassIconButton(
                            icon: Icons.arrow_forward_ios_rounded,
                            size: 36,
                            iconColor: AppTheme.primary,
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 20),

                    // FACULTY CARD
                    CustomCard(
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(builder: (_) => const FacultyRegistrationScreen()),
                        );
                      },
                      child: Row(
                        children: [
                          const CategoryGradientCircle(
                            icon: Icons.person_pin_outlined,
                            colors: [Color(0xFFC4B6E8), Color(0xFF8496E6)],
                            size: 56,
                          ),
                          const SizedBox(width: 18),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Text(
                                      "FACULTY",
                                      style: AppTheme.labelUppercase(
                                        context,
                                        color: AppTheme.primary,
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                      decoration: BoxDecoration(
                                        color: AppTheme.primary.withOpacity(0.12),
                                        borderRadius: BorderRadius.circular(AppTheme.radiusPill),
                                      ),
                                      child: Text(
                                        "Host",
                                        style: AppTheme.captionStyle(context, color: AppTheme.primary)
                                            .copyWith(fontSize: 10),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  "Faculty Account",
                                  style: AppTheme.headlineMd(context),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  "Publish classroom sessions, monitor live presence, and export reports.",
                                  style: AppTheme.bodySm(context),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          const GlassIconButton(
                            icon: Icons.arrow_forward_ios_rounded,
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
          ],
        ),
      ),
    );
  }
}
