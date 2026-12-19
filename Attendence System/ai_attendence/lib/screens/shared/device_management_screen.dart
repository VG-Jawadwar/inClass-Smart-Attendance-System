import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../config/app_theme.dart';
import '../../providers/auth_provider.dart';
import '../../widgets/custom_card.dart';
import '../../widgets/custom_button.dart';
import '../../widgets/daydream_widgets.dart';
import '../../widgets/status_chip.dart';

class DeviceManagementScreen extends StatelessWidget {
  const DeviceManagementScreen({super.key});

  void _onUnbindDevice(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text("Remove Trusted Device?"),
        content: const Text(
          "Removing your trusted device may require re-verification before you can mark attendance for active sessions.",
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text("Cancel"),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppTheme.absentRed),
            onPressed: () async {
              Navigator.pop(ctx);
              final auth = Provider.of<AuthProvider>(context, listen: false);
              await auth.unbindCurrentDevice();
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text("Trusted device removed. Re-verification will be required."),
                    backgroundColor: AppTheme.warningOrange,
                  ),
                );
              }
            },
            child: const Text("Remove Device"),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = Provider.of<AuthProvider>(context);
    final user = auth.currentUser;
    final isBound = user?.isDeviceBound ?? true;

    return DaydreamBackground(
      child: Scaffold(
        backgroundColor: AppTheme.getBackground(context),
        body: SafeArea(
          child: Column(
            children: [
              const DaydreamTopBar(
                eyebrow: "HARDWARE SECURITY",
                title: "Device Management",
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.all(24.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      CustomCard(
                        isGlass: true,
                        borderRadius: AppTheme.radiusXl,
                        padding: const EdgeInsets.all(22),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                CategoryGradientCircle(
                                  icon: isBound ? Icons.phonelink_lock_outlined : Icons.phonelink_off_outlined,
                                  colors: isBound
                                      ? [AppTheme.presentGreen, const Color(0xFF06B6D4)]
                                      : [AppTheme.warningOrange, const Color(0xFFF97316)],
                                  size: 48,
                                ),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        "Current Device",
                                        style: AppTheme.headlineMd(context).copyWith(fontSize: 17, fontWeight: FontWeight.w500),
                                      ),
                                      const SizedBox(height: 6),
                                      StatusChip(
                                        label: isBound ? "Trusted Device ✓" : "Device Unbound",
                                        type: isBound ? StatusType.present : StatusType.upcoming,
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            const Divider(height: 26),
                            Text(
                              "Trusted device binding ensures that attendance can only be submitted from your registered smartphone.",
                              style: AppTheme.bodySm(context).copyWith(fontSize: 13.5, height: 1.5),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 24),
                      if (isBound)
                        CustomButton(
                          text: "Remove Device Binding",
                          icon: Icons.link_off_rounded,
                          isSecondary: true,
                          onPressed: () => _onUnbindDevice(context),
                        ),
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
