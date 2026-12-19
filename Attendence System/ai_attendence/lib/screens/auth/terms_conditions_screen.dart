import 'package:flutter/material.dart';
import '../../config/app_config.dart';
import '../../config/app_theme.dart';
import '../../widgets/custom_button.dart';
import '../../widgets/custom_card.dart';
import '../../widgets/daydream_widgets.dart';
import 'user_type_screen.dart';

class TermsConditionsScreen extends StatefulWidget {
  final bool isRegistrationFlow;

  const TermsConditionsScreen({
    super.key,
    this.isRegistrationFlow = true,
  });

  @override
  State<TermsConditionsScreen> createState() => _TermsConditionsScreenState();
}

class _TermsConditionsScreenState extends State<TermsConditionsScreen> {
  bool _isAccepted = false;

  @override
  Widget build(BuildContext context) {
    final dark = AppTheme.isDark(context);

    return DaydreamBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: Column(
          children: [
            DaydreamTopBar(
              eyebrow: widget.isRegistrationFlow ? "Compliance" : "Legal",
              title: widget.isRegistrationFlow ? "Terms & Consent" : "Terms & Conditions",
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(AppTheme.gutter, 16, AppTheme.gutter, 20),
                child: Column(
                  children: [
                    Expanded(
                      child: CustomCard(
                        padding: const EdgeInsets.all(AppTheme.cardPadding),
                        child: SingleChildScrollView(
                          physics: const BouncingScrollPhysics(),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  const CategoryGradientCircle(
                                    icon: Icons.verified_user_outlined,
                                    size: 44,
                                  ),
                                  const SizedBox(width: 14),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          widget.isRegistrationFlow
                                              ? "BIOMETRIC CONSENT"
                                              : "INSTITUTIONAL POLICY",
                                          style: AppTheme.labelUppercase(context),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          "Terms of Use",
                                          style: AppTheme.headlineMd(context),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 18),
                              const Divider(),
                              const SizedBox(height: 10),

                              const _TermsSection(
                                stepNumber: "1",
                                title: "Face Recognition Consent",
                                content:
                                    "By registering on this platform, you explicitly consent to the collection and processing of facial image data (3 reference angle photos) solely for authenticating your identity and recording academic class attendance.",
                              ),
                              const _TermsSection(
                                stepNumber: "2",
                                title: "Biometric Data Security",
                                content:
                                    "Face images captured during registration and daily sessions are securely transformed into 512-dimension mathematical embeddings via InsightFace. Raw photos are not shared with any third party.",
                              ),
                              const _TermsSection(
                                stepNumber: "3",
                                title: "Dynamic Geo-fence Location",
                                content:
                                    "Attendance marking verifies that your device GPS coordinates fall within the dynamic classroom radius created by faculty. Location is queried only during active attendance submission.",
                              ),
                              const _TermsSection(
                                stepNumber: "4",
                                title: "Trusted Device Binding",
                                content:
                                    "To eliminate proxy attendance, your account is bound to your trusted smartphone device ID. Submissions from unregistered devices will be prevented.",
                              ),
                              const _TermsSection(
                                stepNumber: "5",
                                title: "Anti-Spoofing & Academic Integrity",
                                content:
                                    "Any attempts to spoof GPS coordinates, bypass liveness detection, or submit attendance fraudulently are strictly prohibited and subject to institutional disciplinary review.",
                              ),
                              const _TermsSection(
                                stepNumber: "6",
                                title: "${AppConfig.agentName} AI Privacy",
                                content:
                                    "The embedded ${AppConfig.agentName} AI assistant in ${AppConfig.appName} provides guidance on attendance policies and records. It does not alter official attendance records.",
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),

                    if (widget.isRegistrationFlow) ...[
                      const SizedBox(height: 16),
                      CustomCard(
                        borderRadius: AppTheme.radiusMd,
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                        borderColor: _isAccepted ? AppTheme.primary.withOpacity(0.45) : null,
                        onTap: () => setState(() => _isAccepted = !_isAccepted),
                        child: Row(
                          children: [
                            Checkbox(
                              value: _isAccepted,
                              activeColor: AppTheme.primary,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(6),
                              ),
                              onChanged: (val) => setState(() => _isAccepted = val ?? false),
                            ),
                            Expanded(
                              child: Text(
                                "I have read and agree to the Biometric Consent & Terms of Use",
                                style: AppTheme.bodySm(
                                  context,
                                  color: AppTheme.getTextPrimary(context),
                                ).copyWith(fontWeight: FontWeight.w600),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                      CustomButton(
                        text: "Continue to Role Selection",
                        icon: Icons.arrow_forward_rounded,
                        onPressed: _isAccepted
                            ? () {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(builder: (_) => const UserTypeScreen()),
                                );
                              }
                            : null,
                      ),
                    ] else ...[
                      const SizedBox(height: 16),
                      CustomCard(
                        borderRadius: AppTheme.radiusMd,
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.check_circle_outline_rounded,
                              color: dark ? const Color(0xFF5AD09B) : AppTheme.presentGreen,
                              size: 20,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              "Accepted during registration • Policy Active",
                              style: AppTheme.labelMd(
                                context,
                                color: dark ? const Color(0xFF5AD09B) : AppTheme.presentGreen,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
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

class _TermsSection extends StatelessWidget {
  final String stepNumber;
  final String title;
  final String content;

  const _TermsSection({
    required this.stepNumber,
    required this.title,
    required this.content,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10.0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 28,
            height: 28,
            decoration: BoxDecoration(
              color: AppTheme.primary.withOpacity(0.14),
              shape: BoxShape.circle,
              border: Border.all(color: AppTheme.primary.withOpacity(0.25)),
            ),
            child: Center(
              child: Text(
                stepNumber,
                style: AppTheme.labelMd(context, color: AppTheme.primary).copyWith(fontSize: 12),
              ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: AppTheme.labelMd(context).copyWith(fontSize: 14),
                ),
                const SizedBox(height: 4),
                Text(
                  content,
                  style: AppTheme.bodySm(context).copyWith(height: 1.5),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
