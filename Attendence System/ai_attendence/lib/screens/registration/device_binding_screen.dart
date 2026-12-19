import 'package:flutter/material.dart';
import '../../config/app_theme.dart';
import '../../widgets/custom_button.dart';
import '../../widgets/custom_card.dart';
import '../../widgets/daydream_widgets.dart';
import '../../services/device_binding_service.dart';

class DeviceBindingScreen extends StatefulWidget {
  const DeviceBindingScreen({super.key});

  @override
  State<DeviceBindingScreen> createState() => _DeviceBindingScreenState();
}

class _DeviceBindingScreenState extends State<DeviceBindingScreen> {
  String _deviceId = "";
  bool _isBound = false;

  @override
  void initState() {
    super.initState();
    _loadDevice();
  }

  void _loadDevice() async {
    final devId = await DeviceBindingService.getDeviceId();
    if (mounted) {
      setState(() {
        _deviceId = devId;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return DaydreamBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: Column(
          children: [
            const DaydreamTopBar(
              eyebrow: "Security",
              title: "Device Binding",
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(AppTheme.gutter),
                child: Column(
                  children: [
                    CustomCard(
                      padding: const EdgeInsets.all(AppTheme.cardPadding),
                      child: Column(
                        children: [
                          const CategoryGradientCircle(
                            icon: Icons.phonelink_lock_outlined,
                            size: 64,
                          ),
                          const SizedBox(height: 18),
                          const EyebrowHeadline(
                            eyebrow: "Hardware Identity",
                            title: "Device Association",
                            alignment: CrossAxisAlignment.center,
                          ),
                          const SizedBox(height: 12),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                            decoration: BoxDecoration(
                              color: AppTheme.getGlassSurface(context, opacity: 0.45),
                              borderRadius: BorderRadius.circular(AppTheme.radiusPill),
                              border: Border.all(color: AppTheme.getBorder(context)),
                            ),
                            child: Text(
                              "ID: $_deviceId",
                              style: AppTheme.monoCode(context),
                            ),
                          ),
                          const SizedBox(height: 24),
                          CustomButton(
                            text: _isBound ? "Device Bound ✓" : "Bind This Device",
                            onPressed: () {
                              setState(() {
                                _isBound = true;
                              });
                            },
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
