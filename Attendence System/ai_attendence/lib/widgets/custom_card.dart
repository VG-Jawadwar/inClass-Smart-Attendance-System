import 'dart:ui';
import 'package:flutter/material.dart';
import '../config/app_theme.dart';
import 'daydream_animations.dart';

class CustomCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final VoidCallback? onTap;
  final Color? borderColor;
  final Color? backgroundColor;
  final double borderRadius;
  final bool isGlass;

  const CustomCard({
    super.key,
    required this.child,
    this.padding,
    this.margin,
    this.onTap,
    this.borderColor,
    this.backgroundColor,
    this.borderRadius = AppTheme.radiusXl,
    this.isGlass = true,
  });

  @override
  Widget build(BuildContext context) {
    final dark = AppTheme.isDark(context);
    final baseColor = backgroundColor ?? (dark ? AppTheme.surfaceDark : Colors.white);
    final resolvedOpacity = dark ? 0.56 : 0.40;
    final resolvedBorder = borderColor ??
        (dark
            ? Colors.white.withOpacity(0.14)
            : Colors.white.withOpacity(0.60));

    Widget cardContent = Container(
      margin: margin,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(borderRadius),
        child: BackdropFilter(
          filter: ImageFilter.blur(
            sigmaX: isGlass ? 22 : 12,
            sigmaY: isGlass ? 22 : 12,
          ),
          child: Container(
            padding: padding ?? const EdgeInsets.all(AppTheme.cardPadding),
            decoration: BoxDecoration(
              color: baseColor.withOpacity(isGlass ? resolvedOpacity : (dark ? 0.72 : 0.55)),
              borderRadius: BorderRadius.circular(borderRadius),
              border: Border.all(color: resolvedBorder, width: 1.0),
              boxShadow: AppTheme.shadowCardProminent(dark),
            ),
            child: child,
          ),
        ),
      ),
    );

    if (onTap != null) {
      return SpringPressScale(
        onTap: onTap,
        pressedScale: 0.972,
        child: cardContent,
      );
    }

    return cardContent;
  }
}
