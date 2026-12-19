import 'package:flutter/material.dart';
import '../../config/app_config.dart';
import '../../config/app_theme.dart';
import '../../widgets/custom_card.dart';
import '../../widgets/daydream_widgets.dart';

class AboutUsScreen extends StatelessWidget {
  const AboutUsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final dark = AppTheme.isDark(context);

    return DaydreamBackground(
      child: Scaffold(
        backgroundColor: AppTheme.getBackground(context),
        body: SafeArea(
          child: Column(
            children: [
              const DaydreamTopBar(
                eyebrow: "PLATFORM INFO",
                title: "About ${AppConfig.appName}",
              ),
              Expanded(
                child: SingleChildScrollView(
                  physics: const BouncingScrollPhysics(),
                  padding: const EdgeInsets.symmetric(
                      horizontal: 24.0, vertical: 14.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Hero Brand Section
                      Center(
                        child: Column(
                          children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(24),
                              child: SizedBox(
                                width: 88,
                                height: 88,
                                child: Transform.scale(
                                  scale: 1.28,
                                  child: Image.asset(
                                    'assets/logo_without_name.png',
                                    fit: BoxFit.cover,
                                    errorBuilder: (_, __, ___) => Container(
                                      decoration: BoxDecoration(
                                        gradient: const LinearGradient(
                                          colors: [
                                            AppTheme.primary,
                                            AppTheme.aiPurple
                                          ],
                                          begin: Alignment.topLeft,
                                          end: Alignment.bottomRight,
                                        ),
                                        borderRadius: BorderRadius.circular(28),
                                        boxShadow:
                                            AppTheme.shadowPrimaryCta(dark),
                                      ),
                                      child: const Center(
                                        child: Icon(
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
                            const SizedBox(height: 18),
                            Text(
                              AppConfig.appName,
                              style: AppTheme.displayMd(context).copyWith(
                                  fontSize: 28, fontWeight: FontWeight.w200),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              AppConfig.collegeName,
                              textAlign: TextAlign.center,
                              style: AppTheme.bodySm(context)
                                  .copyWith(fontSize: 13.5),
                            ),
                            const SizedBox(height: 12),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 14, vertical: 5),
                              decoration: BoxDecoration(
                                color: AppTheme.primary
                                    .withOpacity(dark ? 0.20 : 0.12),
                                borderRadius:
                                    BorderRadius.circular(AppTheme.radiusPill),
                                border: Border.all(
                                  color: AppTheme.primary.withOpacity(0.28),
                                ),
                              ),
                              child: Text(
                                "v${AppConfig.appVersion} • AI Biometric Suite",
                                style: AppTheme.labelUppercase(context,
                                    color: AppTheme.primary),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 28),

                      // About System Card
                      CustomCard(
                        isGlass: true,
                        borderRadius: AppTheme.radiusLg,
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                CategoryGradientCircle(
                                  icon: Icons.school_outlined,
                                  colors: [
                                    AppTheme.primary,
                                    const Color(0xFF38BDF8)
                                  ],
                                  size: 38,
                                ),
                                const SizedBox(width: 12),
                                Text(
                                  "About ${AppConfig.appName}",
                                  style: AppTheme.headlineMd(context).copyWith(
                                      fontSize: 17,
                                      fontWeight: FontWeight.w500),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            Text(
                              "${AppConfig.appName} is an advanced, role-based academic platform tailored for students and faculty. It streamlines classroom attendance tracking using automated deep-learning facial recognition, dynamic GPS geo-fence verification, and trusted device hardware binding.",
                              style: AppTheme.bodySm(context)
                                  .copyWith(fontSize: 13.5, height: 1.55),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),

                      // Key Features Card
                      CustomCard(
                        isGlass: true,
                        borderRadius: AppTheme.radiusLg,
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                CategoryGradientCircle(
                                  icon: Icons.verified_outlined,
                                  colors: [
                                    AppTheme.presentGreen,
                                    const Color(0xFF06B6D4)
                                  ],
                                  size: 38,
                                ),
                                const SizedBox(width: 12),
                                Text(
                                  "Key Capabilities",
                                  style: AppTheme.headlineMd(context).copyWith(
                                      fontSize: 17,
                                      fontWeight: FontWeight.w500),
                                ),
                              ],
                            ),
                            const SizedBox(height: 14),
                            const _FeatureRow(
                              icon: Icons.face_outlined,
                              text:
                                  "3-Angle biometric facial registration & verification",
                            ),
                            const _FeatureRow(
                              icon: Icons.location_on_outlined,
                              text:
                                  "Dynamic classroom geo-fencing (100m session radius)",
                            ),
                            const _FeatureRow(
                              icon: Icons.phonelink_lock_outlined,
                              text:
                                  "Trusted device hardware ID binding against proxies",
                            ),
                            const _FeatureRow(
                              icon: Icons.timer_outlined,
                              text:
                                  "Automated session expiry & live student check-ins",
                            ),
                            const _FeatureRow(
                              icon: Icons.auto_awesome_outlined,
                              text:
                                  "Embedded ${AppConfig.agentName} AI assistant for academic insights",
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),

                      // Technology & AI Overview Card
                      CustomCard(
                        isGlass: true,
                        borderRadius: AppTheme.radiusLg,
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                CategoryGradientCircle(
                                  icon: Icons.auto_awesome_outlined,
                                  colors: [AppTheme.aiPurple, AppTheme.primary],
                                  size: 38,
                                ),
                                const SizedBox(width: 12),
                                Text(
                                  "AI & Technology Stack",
                                  style: AppTheme.headlineMd(context).copyWith(
                                      fontSize: 17,
                                      fontWeight: FontWeight.w500),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            Text(
                              "Architected on InsightFace deep-learning models, high-performance MongoDB Atlas clustering, dynamic geocoding APIs, and automated n8n webhook workflows.",
                              style: AppTheme.bodySm(context)
                                  .copyWith(fontSize: 13.5, height: 1.55),
                            ),
                            const SizedBox(height: 14),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                _TechChip(
                                    label: "InsightFace 512D", isDark: dark),
                                _TechChip(label: "MongoDB Atlas", isDark: dark),
                                _TechChip(label: "Flutter Glass", isDark: dark),
                                _TechChip(label: "GPS Geofence", isDark: dark),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),

                      // Contact & Support Card
                      CustomCard(
                        isGlass: true,
                        borderRadius: AppTheme.radiusLg,
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                CategoryGradientCircle(
                                  icon: Icons.support_agent_outlined,
                                  colors: [
                                    AppTheme.warningOrange,
                                    const Color(0xFFF97316)
                                  ],
                                  size: 38,
                                ),
                                const SizedBox(width: 12),
                                Text(
                                  "Support & Administration",
                                  style: AppTheme.headlineMd(context).copyWith(
                                      fontSize: 17,
                                      fontWeight: FontWeight.w500),
                                ),
                              ],
                            ),
                            const SizedBox(height: 14),
                            Row(
                              children: [
                                Icon(Icons.email_outlined,
                                    size: 16,
                                    color: AppTheme.getTextSecondary(context)),
                                const SizedBox(width: 8),
                                Text(
                                  "vgjawadwar5@gmail.com",
                                  style: AppTheme.bodySm(context)
                                      .copyWith(fontSize: 13),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                Icon(Icons.domain_outlined,
                                    size: 16,
                                    color: AppTheme.getTextSecondary(context)),
                                const SizedBox(width: 8),
                                Text(
                                  "Department of Information Technology",
                                  style: AppTheme.bodySm(context)
                                      .copyWith(fontSize: 13),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 24),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FeatureRow extends StatelessWidget {
  final IconData icon;
  final String text;

  const _FeatureRow({required this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6.0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 17, color: AppTheme.primary),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style:
                  AppTheme.bodySm(context).copyWith(fontSize: 13, height: 1.4),
            ),
          ),
        ],
      ),
    );
  }
}

class _TechChip extends StatelessWidget {
  final String label;
  final bool isDark;

  const _TechChip({required this.label, required this.isDark});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: isDark
            ? Colors.white.withOpacity(0.06)
            : Colors.white.withOpacity(0.65),
        borderRadius: BorderRadius.circular(AppTheme.radiusPill),
        border: Border.all(
          color: AppTheme.getBorder(context),
        ),
      ),
      child: Text(
        label,
        style: AppTheme.labelMd(context).copyWith(fontSize: 11.5),
      ),
    );
  }
}
