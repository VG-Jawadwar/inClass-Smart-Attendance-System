import 'package:flutter/material.dart';
import '../../config/app_theme.dart';
import '../../widgets/custom_button.dart';
import '../../widgets/custom_card.dart';
import '../../widgets/daydream_widgets.dart';
import '../student/student_dashboard.dart';

class RegistrationSuccessScreen extends StatelessWidget {
  final String name;
  final String rollNumber;
  final String studentClass;

  const RegistrationSuccessScreen({
    super.key,
    required this.name,
    required this.rollNumber,
    required this.studentClass,
  });

  @override
  Widget build(BuildContext context) {
    final dark = AppTheme.isDark(context);

    return DaydreamBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(AppTheme.gutter),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const SizedBox(height: 24),
                const CategoryGradientCircle(
                  icon: Icons.check_rounded,
                  colors: [Color(0xFF5AD09B), Color(0xFF2E9E72)],
                  size: 84,
                ),
                const SizedBox(height: 24),
                const EyebrowHeadline(
                  eyebrow: "Onboarding Complete",
                  title: "Account Verified",
                  alignment: CrossAxisAlignment.center,
                ),
                const SizedBox(height: 10),
                Text(
                  "Your student account has been registered and verified in the database.",
                  textAlign: TextAlign.center,
                  style: AppTheme.bodyMd(
                    context,
                    color: AppTheme.getTextSecondary(context),
                  ),
                ),
                const SizedBox(height: 32),

                CustomCard(
                  padding: const EdgeInsets.all(AppTheme.cardPadding),
                  child: Column(
                    children: [
                      _InfoItem(label: "STUDENT NAME", value: name),
                      const Divider(height: 24),
                      _InfoItem(label: "ROLL NUMBER", value: rollNumber),
                      const Divider(height: 24),
                      _InfoItem(label: "CLASS / DIVISION", value: studentClass),
                      const Divider(height: 24),
                      _InfoItem(
                        label: "FACE VERIFICATION",
                        value: "Registered (3 Photos) ✓",
                        valueColor: dark ? const Color(0xFF5AD09B) : AppTheme.presentGreen,
                      ),
                      const Divider(height: 24),
                      _InfoItem(
                        label: "DEVICE BINDING",
                        value: "Bound & Trusted ✓",
                        valueColor: dark ? const Color(0xFF5AD09B) : AppTheme.presentGreen,
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 32),

                CustomButton(
                  text: "Go to Dashboard",
                  icon: Icons.arrow_forward_rounded,
                  onPressed: () {
                    Navigator.of(context).pushAndRemoveUntil(
                      MaterialPageRoute(builder: (_) => const StudentDashboard()),
                      (route) => false,
                    );
                  },
                ),
                const SizedBox(height: 16),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _InfoItem extends StatelessWidget {
  final String label;
  final String value;
  final Color? valueColor;

  const _InfoItem({
    required this.label,
    required this.value,
    this.valueColor,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: AppTheme.labelUppercase(context)),
        const SizedBox(width: 12),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.right,
            style: AppTheme.labelMd(context, color: valueColor),
          ),
        ),
      ],
    );
  }
}
