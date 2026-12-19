import 'dart:math' as math;
import 'dart:ui';
import 'package:flutter/material.dart';
import '../config/app_theme.dart';
import 'daydream_animations.dart';

/// Mandatory atmospheric diagonal gradient backdrop (`DESIGN.md`).
/// Gently breathes & drifts in the background so frosted glass surfaces feel alive.
class DaydreamBackground extends StatefulWidget {
  final Widget child;

  const DaydreamBackground({super.key, required this.child});

  @override
  State<DaydreamBackground> createState() => _DaydreamBackgroundState();
}

class _DaydreamBackgroundState extends State<DaydreamBackground>
    with SingleTickerProviderStateMixin {
  late final AnimationController _orbCtrl;

  @override
  void initState() {
    super.initState();
    _orbCtrl = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 9),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _orbCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final dark = AppTheme.isDark(context);
    return Container(
      decoration: AppTheme.pageBackgroundDecoration(context),
      child: AnimatedBuilder(
        animation: _orbCtrl,
        builder: (context, child) {
          final t = Curves.easeInOutSine.transform(_orbCtrl.value);
          final dx = math.sin(t * math.pi) * 16.0;
          final dy = (t - 0.5) * 26.0;
          final scale = 0.96 + (t * 0.08);

          return Stack(
            fit: StackFit.expand,
            children: [
              // Subtle diffused atmospheric orbs (mesh light for glass refraction)
              Positioned(
                top: -110 + dy,
                right: -90 - dx,
                child: IgnorePointer(
                  child: Transform.scale(
                    scale: scale,
                    child: Container(
                      width: 340,
                      height: 340,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: RadialGradient(
                          colors: dark
                              ? [
                                  AppTheme.primary.withOpacity(0.16),
                                  Colors.transparent,
                                ]
                              : [
                                  AppTheme.primary.withOpacity(0.30),
                                  AppTheme.illusSkyLavender.withOpacity(0.22),
                                  Colors.transparent,
                                ],
                          stops: dark ? const [0.0, 1.0] : const [0.0, 0.5, 1.0],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              if (!dark)
                Positioned(
                  top: 170 - dy,
                  left: -120 + dx,
                  child: IgnorePointer(
                    child: Transform.scale(
                      scale: 1.04 - (t * 0.08),
                      child: Container(
                        width: 320,
                        height: 320,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: RadialGradient(
                            colors: [
                              AppTheme.illusSkyBlush.withOpacity(0.62),
                              AppTheme.illusCloudCream.withOpacity(0.25),
                              Colors.transparent,
                            ],
                            stops: const [0.0, 0.55, 1.0],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              if (!dark)
                Positioned(
                  bottom: 60 + dy * 0.6,
                  right: -90 + dx,
                  child: IgnorePointer(
                    child: Container(
                      width: 300,
                      height: 300,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: RadialGradient(
                          colors: [
                            const Color(0xFFA5C4EA).withOpacity(0.40),
                            AppTheme.primary.withOpacity(0.16),
                            Colors.transparent,
                          ],
                          stops: const [0.0, 0.55, 1.0],
                        ),
                      ),
                    ),
                  ),
                ),
              Positioned(
                bottom: -95 - dy,
                left: -75 + dx,
                child: IgnorePointer(
                  child: Transform.scale(
                    scale: scale,
                    child: Container(
                      width: 320,
                      height: 320,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: RadialGradient(
                          colors: dark
                              ? [
                                  const Color(0xFF3E3548).withOpacity(0.22),
                                  Colors.transparent,
                                ]
                              : [
                                  AppTheme.illusCloudCream.withOpacity(0.85),
                                  AppTheme.secondary.withOpacity(0.45),
                                  Colors.transparent,
                                ],
                          stops: dark ? const [0.0, 1.0] : const [0.0, 0.55, 1.0],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              child!,
            ],
          );
        },
        child: widget.child,
      ),
    );
  }
}

/// Editorial Eyebrow + Light/ExtraLight Headline pair (`DESIGN.md`).
class EyebrowHeadline extends StatelessWidget {
  final String eyebrow;
  final String title;
  final bool large;
  final CrossAxisAlignment alignment;

  const EyebrowHeadline({
    super.key,
    required this.eyebrow,
    required this.title,
    this.large = false,
    this.alignment = CrossAxisAlignment.start,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: alignment,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          eyebrow.toUpperCase(),
          style: AppTheme.labelUppercase(context),
        ),
        const SizedBox(height: 4),
        Text(
          title,
          style: large
              ? AppTheme.displayLg(context)
              : AppTheme.displayMd(context),
        ),
      ],
    );
  }
}

/// Circular 40px frosted glass icon button (`button-icon-glass` in `DESIGN.md`).
class GlassIconButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback? onTap;
  final String? tooltip;
  final Color? iconColor;
  final double size;

  const GlassIconButton({
    super.key,
    required this.icon,
    this.onTap,
    this.tooltip,
    this.iconColor,
    this.size = 40,
  });

  @override
  Widget build(BuildContext context) {
    final dark = AppTheme.isDark(context);
    final btn = SpringPressScale(
      onTap: onTap,
      pressedScale: 0.90,
      child: ClipOval(
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
          child: Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: dark
                  ? AppTheme.surfaceDark.withOpacity(0.65)
                  : Colors.white.withOpacity(0.60),
              border: Border.all(
                color: dark
                    ? Colors.white.withOpacity(0.16)
                    : Colors.white.withOpacity(0.60),
              ),
              boxShadow: AppTheme.shadowMicro(dark),
            ),
            child: Icon(
              icon,
              size: 20,
              color: iconColor ?? AppTheme.getTextPrimary(context),
            ),
          ),
        ),
      ),
    );

    if (tooltip != null && tooltip!.isNotEmpty) {
      return Tooltip(message: tooltip!, child: btn);
    }
    return btn;
  }
}

/// Sticky ultra-translucent top bar (`top-app-bar` in `DESIGN.md`).
class DaydreamTopBar extends StatelessWidget {
  final String title;
  final String? eyebrow;
  final bool showBack;
  final VoidCallback? onBack;
  final List<Widget>? actions;

  const DaydreamTopBar({
    super.key,
    required this.title,
    this.eyebrow,
    this.showBack = true,
    this.onBack,
    this.actions,
  });

  @override
  Widget build(BuildContext context) {
    final dark = AppTheme.isDark(context);
    return ClipRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
        child: Container(
          decoration: BoxDecoration(
            color: dark
                ? AppTheme.surfaceDark.withOpacity(0.35)
                : Colors.white.withOpacity(0.20),
            border: Border(
              bottom: BorderSide(
                color: dark
                    ? Colors.white.withOpacity(0.10)
                    : Colors.white.withOpacity(0.40),
                width: 1,
              ),
            ),
          ),
          child: SafeArea(
            bottom: false,
            child: Container(
              height: 68,
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Row(
                children: [
                  if (showBack && Navigator.of(context).canPop())
                    GlassIconButton(
                      icon: Icons.arrow_back_ios_new_rounded,
                      onTap: onBack ?? () => Navigator.of(context).pop(),
                      tooltip: 'Back',
                    )
                  else
                    const SizedBox(width: 40),
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        if (eyebrow != null && eyebrow!.isNotEmpty) ...[
                          Text(
                            eyebrow!.toUpperCase(),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTheme.labelUppercase(context),
                          ),
                          const SizedBox(height: 2),
                        ],
                        Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTheme.headlineMd(context),
                        ),
                      ],
                    ),
                  ),
                  if (actions != null && actions!.isNotEmpty)
                    Row(mainAxisSize: MainAxisSize.min, children: actions!)
                  else
                    const SizedBox(width: 40),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Pill-shaped glass text link (`button-text` in `DESIGN.md`, e.g., "View All").
class GlassTextPill extends StatelessWidget {
  final String label;
  final VoidCallback onTap;
  final IconData? icon;

  const GlassTextPill({
    super.key,
    required this.label,
    required this.onTap,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    final dark = AppTheme.isDark(context);
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppTheme.radiusPill),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: dark
                ? AppTheme.surfaceDark.withOpacity(0.55)
                : Colors.white.withOpacity(0.45),
            borderRadius: BorderRadius.circular(AppTheme.radiusPill),
            border: Border.all(
              color: dark
                  ? Colors.white.withOpacity(0.14)
                  : Colors.white.withOpacity(0.60),
            ),
            boxShadow: AppTheme.shadowMicro(dark),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(icon, size: 14, color: AppTheme.primary),
                const SizedBox(width: 4),
              ],
              Text(
                label,
                style: AppTheme.bodySm(context, color: AppTheme.primary).copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Quick-action vertical glass tile (`button-secondary` in `DESIGN.md`).
class GlassSecondaryTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final Color? iconColor;

  const GlassSecondaryTile({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.iconColor,
  });

  @override
  Widget build(BuildContext context) {
    final dark = AppTheme.isDark(context);
    return SpringPressScale(
      onTap: onTap,
      pressedScale: 0.95,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AppTheme.radiusLg),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 16),
            decoration: BoxDecoration(
              color: dark
                  ? AppTheme.surfaceDark.withOpacity(0.50)
                  : Colors.white.withOpacity(0.40),
              borderRadius: BorderRadius.circular(AppTheme.radiusLg),
              border: Border.all(
                color: dark
                    ? Colors.white.withOpacity(0.14)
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
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  width: 40,
                  height: 40,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: dark
                          ? Colors.white.withOpacity(0.10)
                          : Colors.white.withOpacity(0.60),
                      border: Border.all(
                        color: dark
                            ? Colors.white.withOpacity(0.14)
                            : Colors.white.withOpacity(0.40),
                      ),
                      boxShadow: AppTheme.shadowMicro(dark),
                    ),
                    child: Icon(
                      icon,
                      size: 20,
                      color: iconColor ?? AppTheme.primary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    label,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppTheme.bodySm(
                      context,
                      color: AppTheme.getTextPrimary(context).withOpacity(0.85),
                    ).copyWith(fontWeight: FontWeight.w600),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
  }
}

/// Nested glass metadata sub-card (`rounded-3xl`, `p-3.5`, white circle + eyebrow/value).
class GlassMetadataSubCard extends StatelessWidget {
  final IconData icon;
  final String eyebrow;
  final String value;
  final Color? iconColor;

  const GlassMetadataSubCard({
    super.key,
    required this.icon,
    required this.eyebrow,
    required this.value,
    this.iconColor,
  });

  @override
  Widget build(BuildContext context) {
    final dark = AppTheme.isDark(context);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: dark
            ? Colors.white.withOpacity(0.06)
            : Colors.white.withOpacity(0.40),
        borderRadius: BorderRadius.circular(AppTheme.radiusMd),
        border: Border.all(
          color: dark
              ? Colors.white.withOpacity(0.12)
              : Colors.white.withOpacity(0.50),
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: dark
                  ? Colors.white.withOpacity(0.10)
                  : Colors.white.withOpacity(0.75),
            ),
            child: Icon(icon, size: 16, color: iconColor ?? AppTheme.primary),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  eyebrow.toUpperCase(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTheme.labelUppercase(context).copyWith(fontSize: 9),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTheme.labelMd(context),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// 56px Avatar with 4px frosted white-alpha ring (`avatar` in `DESIGN.md`).
class GlassAvatar extends StatelessWidget {
  final String initials;
  final double size;
  final Color? textColor;

  const GlassAvatar({
    super.key,
    required this.initials,
    this.size = 56,
    this.textColor,
  });

  @override
  Widget build(BuildContext context) {
    final dark = AppTheme.isDark(context);
    return Container(
      width: size,
      height: size,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: dark
            ? Colors.white.withOpacity(0.10)
            : Colors.white.withOpacity(0.40),
        border: Border.all(
          color: dark
              ? Colors.white.withOpacity(0.18)
              : Colors.white.withOpacity(0.60),
        ),
        boxShadow: [
          BoxShadow(
            color: dark
                ? Colors.black.withOpacity(0.25)
                : AppTheme.primary.withOpacity(0.15),
            blurRadius: 24,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Container(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              AppTheme.primary.withOpacity(0.22),
              AppTheme.illusSkyLavender.withOpacity(0.45),
            ],
          ),
        ),
        child: Center(
          child: Text(
            initials,
            style: AppTheme.labelMd(
              context,
              color: textColor ?? AppTheme.primary,
            ).copyWith(fontSize: size * 0.30),
          ),
        ),
      ),
    );
  }
}

/// Soft 2-stop gradient categorical circle (`categorical brand mark` in `DESIGN.md`).
class CategoryGradientCircle extends StatelessWidget {
  final IconData icon;
  final List<Color>? colors;
  final double size;

  const CategoryGradientCircle({
    super.key,
    required this.icon,
    this.colors,
    this.size = 44,
  });

  @override
  Widget build(BuildContext context) {
    final palette = colors ??
        const [
          Color(0xFFA2B1EC),
          Color(0xFF8496E6),
        ];
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: palette,
        ),
        boxShadow: [
          BoxShadow(
            color: palette.last.withOpacity(0.25),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Icon(icon, color: Colors.white, size: size * 0.48),
    );
  }
}
