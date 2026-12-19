import 'dart:ui';
import 'package:flutter/material.dart';
import '../config/app_theme.dart';
import 'daydream_animations.dart';

class CustomButton extends StatelessWidget {
  final String text;
  final VoidCallback? onPressed;
  final bool isLoading;
  final bool isSecondary;
  final bool isAiStyle;
  final bool isTonal;
  final IconData? icon;
  final double? width;
  final double height;

  const CustomButton({
    super.key,
    required this.text,
    this.onPressed,
    this.isLoading = false,
    this.isSecondary = false,
    this.isAiStyle = false,
    this.isTonal = false,
    this.icon,
    this.width,
    this.height = 56,
  });

  @override
  Widget build(BuildContext context) {
    final dark = AppTheme.isDark(context);
    final double radius = isSecondary ? AppTheme.radiusLg : AppTheme.radiusXl;
    Color textColor = AppTheme.onPrimary;
    BoxDecoration decoration;

    if (onPressed == null && !isLoading) {
      decoration = BoxDecoration(
        color: dark
            ? Colors.white.withOpacity(0.08)
            : Colors.white.withOpacity(0.35),
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(
          color: dark
              ? Colors.white.withOpacity(0.12)
              : Colors.white.withOpacity(0.55),
        ),
      );
      textColor = AppTheme.getTextMuted(context);
    } else if (isTonal) {
      decoration = BoxDecoration(
        color: AppTheme.primary.withOpacity(dark ? 0.20 : 0.12),
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(
          color: AppTheme.primary.withOpacity(0.28),
        ),
      );
      textColor = AppTheme.primary;
    } else if (isSecondary) {
      decoration = BoxDecoration(
        color: dark
            ? AppTheme.surfaceDark.withOpacity(0.55)
            : Colors.white.withOpacity(0.40),
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(
          color: dark
              ? Colors.white.withOpacity(0.16)
              : Colors.white.withOpacity(0.60),
        ),
        boxShadow: [
          BoxShadow(
            color: dark
                ? Colors.black.withOpacity(0.20)
                : AppTheme.primary.withOpacity(0.05),
            blurRadius: 20,
            offset: const Offset(0, 4),
          ),
        ],
      );
      textColor = AppTheme.getTextPrimary(context);
    } else {
      decoration = BoxDecoration(
        gradient: isAiStyle
            ? const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFF8496E6), Color(0xFF9EAEEB)],
              )
            : null,
        color: isAiStyle ? null : AppTheme.primary,
        borderRadius: BorderRadius.circular(radius),
        boxShadow: AppTheme.shadowPrimaryCta(dark),
      );
      textColor = AppTheme.onPrimary;
    }

    Widget content = Container(
      width: width ?? double.infinity,
      height: height,
      decoration: decoration,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: Center(
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 220),
            child: isLoading
                ? SizedBox(
                    key: const ValueKey('loading'),
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.2,
                      color: textColor,
                    ),
                  )
                : Row(
                    key: ValueKey(text),
                    mainAxisAlignment: MainAxisAlignment.center,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (icon != null) ...[
                        Icon(icon, color: textColor, size: 20),
                        const SizedBox(width: 8),
                      ],
                      Flexible(
                        child: Text(
                          text,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTheme.labelMd(context, color: textColor)
                              .copyWith(fontSize: 14),
                        ),
                      ),
                    ],
                  ),
          ),
        ),
      ),
    );

    if (isSecondary || isTonal) {
      content = ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
          child: content,
        ),
      );
    }

    return SpringPressScale(
      onTap: isLoading ? null : onPressed,
      pressedScale: 0.965,
      child: content,
    );
  }
}
