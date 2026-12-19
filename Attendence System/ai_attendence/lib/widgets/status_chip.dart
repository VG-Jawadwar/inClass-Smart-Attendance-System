import 'package:flutter/material.dart';
import '../config/app_theme.dart';

enum StatusType {
  present,
  absent,
  active,
  upcoming,
  expired,
  verified,
  warning
}

class StatusChip extends StatelessWidget {
  final String label;
  final StatusType type;
  final IconData? customIcon;

  const StatusChip({
    super.key,
    required this.label,
    required this.type,
    this.customIcon,
  });

  @override
  Widget build(BuildContext context) {
    final dark = AppTheme.isDark(context);
    Color bg;
    Color text;
    IconData icon;

    switch (type) {
      case StatusType.present:
      case StatusType.verified:
        bg = dark ? AppTheme.presentBgDark : AppTheme.presentBg;
        text = dark ? const Color(0xFF5AD09B) : AppTheme.presentGreen;
        icon = Icons.check_circle_outline_rounded;
        break;
      case StatusType.absent:
        bg = dark ? AppTheme.absentBgDark : AppTheme.absentBg;
        text = dark ? const Color(0xFFF39CA5) : AppTheme.absentRed;
        icon = Icons.cancel_outlined;
        break;
      case StatusType.active:
        bg = dark ? AppTheme.activeBgDark : AppTheme.activeBg;
        text = AppTheme.primary;
        icon = Icons.radio_button_checked_rounded;
        break;
      case StatusType.upcoming:
        bg = dark
            ? Colors.white.withOpacity(0.08)
            : Colors.white.withOpacity(0.55);
        text = AppTheme.getTextSecondary(context);
        icon = Icons.schedule_rounded;
        break;
      case StatusType.expired:
        bg = dark
            ? Colors.white.withOpacity(0.06)
            : Colors.white.withOpacity(0.45);
        text = AppTheme.getTextMuted(context);
        icon = Icons.timer_off_outlined;
        break;
      case StatusType.warning:
        bg = dark ? AppTheme.warningBgDark : AppTheme.warningBg;
        text = dark ? const Color(0xFFF0B873) : AppTheme.warningOrange;
        icon = Icons.warning_amber_rounded;
        break;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: bg.withOpacity(dark ? 0.85 : 0.80),
        borderRadius: BorderRadius.circular(AppTheme.radiusPill),
        border: Border.all(
          color: dark ? text.withOpacity(0.28) : Colors.white.withOpacity(0.65),
          width: 1.0,
        ),
        boxShadow: AppTheme.shadowMicro(dark),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(customIcon ?? icon, size: 13, color: text),
          const SizedBox(width: 5),
          Text(
            label,
            style: AppTheme.captionStyle(context, color: text),
          ),
        ],
      ),
    );
  }
}
