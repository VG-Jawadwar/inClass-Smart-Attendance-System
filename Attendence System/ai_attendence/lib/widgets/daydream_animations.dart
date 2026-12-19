import 'dart:async';
import 'dart:ui';
import 'package:flutter/material.dart';
import '../config/app_theme.dart';

/// Global stretchy bouncing scroll physics across all platforms (Student,
/// Faculty, and Shared screens) — eliminates stiff/static Android scroll stops.
class StretchyScrollBehavior extends MaterialScrollBehavior {
  const StretchyScrollBehavior();

  @override
  ScrollPhysics getScrollPhysics(BuildContext context) {
    return const BouncingScrollPhysics(
      parent: AlwaysScrollableScrollPhysics(),
    );
  }

  @override
  Widget buildOverscrollIndicator(
    BuildContext context,
    Widget child,
    ScrollableDetails details,
  ) {
    return child;
  }
}

/// Smooth fluid page route transition (subtle scale + upward glide + fade)
/// applied globally in `ThemeData.pageTransitionsTheme`.
class DaydreamPageTransitionsBuilder extends PageTransitionsBuilder {
  const DaydreamPageTransitionsBuilder();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    final curved = CurvedAnimation(
      parent: animation,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic,
    );
    final slide = Tween<Offset>(
      begin: const Offset(0.0, 0.045),
      end: Offset.zero,
    ).animate(curved);
    final scale = Tween<double>(begin: 0.965, end: 1.0).animate(curved);

    return FadeTransition(
      opacity: curved,
      child: SlideTransition(
        position: slide,
        child: ScaleTransition(
          scale: scale,
          child: child,
        ),
      ),
    );
  }
}

/// Tactile stretchy press-down scale (`0.965`) with springy `easeOutBack` release.
class SpringPressScale extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  final double pressedScale;
  final BorderRadius? borderRadius;

  const SpringPressScale({
    super.key,
    required this.child,
    this.onTap,
    this.pressedScale = 0.965,
    this.borderRadius,
  });

  @override
  State<SpringPressScale> createState() => _SpringPressScaleState();
}

class _SpringPressScaleState extends State<SpringPressScale> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    if (widget.onTap == null) return widget.child;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => setState(() => _pressed = true),
      onTapUp: (_) {
        setState(() => _pressed = false);
        widget.onTap?.call();
      },
      onTapCancel: () => setState(() => _pressed = false),
      child: AnimatedScale(
        scale: _pressed ? widget.pressedScale : 1.0,
        duration: Duration(milliseconds: _pressed ? 110 : 260),
        curve: _pressed ? Curves.easeOut : Curves.easeOutBack,
        child: widget.child,
      ),
    );
  }
}

/// Staggered spring-like entrance animation for cards, KPIs, and list items.
class DaydreamEntrance extends StatefulWidget {
  final Widget child;
  final int index;
  final Duration duration;
  final double offsetY;

  const DaydreamEntrance({
    super.key,
    required this.child,
    this.index = 0,
    this.duration = const Duration(milliseconds: 420),
    this.offsetY = 20,
  });

  @override
  State<DaydreamEntrance> createState() => _DaydreamEntranceState();
}

class _DaydreamEntranceState extends State<DaydreamEntrance>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _opacity;
  late final Animation<double> _slide;
  late final Animation<double> _scale;
  Timer? _delayTimer;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: widget.duration);
    final curved = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOutCubic,
    );
    _opacity = Tween<double>(begin: 0.0, end: 1.0).animate(curved);
    _slide = Tween<double>(begin: widget.offsetY, end: 0.0).animate(curved);
    _scale = Tween<double>(begin: 0.965, end: 1.0).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeOutBack),
    );

    final delayMs = (widget.index * 45).clamp(0, 360);
    if (delayMs == 0) {
      _controller.forward();
    } else {
      _delayTimer = Timer(Duration(milliseconds: delayMs), () {
        if (mounted) _controller.forward();
      });
    }
  }

  @override
  void dispose() {
    _delayTimer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        return Opacity(
          opacity: _opacity.value.clamp(0.0, 1.0),
          child: Transform.translate(
            offset: Offset(0, _slide.value),
            child: Transform.scale(
              scale: _scale.value,
              child: child,
            ),
          ),
        );
      },
      child: widget.child,
    );
  }
}

/// Preserves state of all `IndexedStack` tabs while animating tab switches with
/// a smooth fade + subtle upward glide and spring scale.
class AnimatedTabIndexedStack extends StatelessWidget {
  final int index;
  final List<Widget> children;

  const AnimatedTabIndexedStack({
    super.key,
    required this.index,
    required this.children,
  });

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: List.generate(children.length, (i) {
        final isActive = i == index;
        return IgnorePointer(
          ignoring: !isActive,
          child: AnimatedOpacity(
            opacity: isActive ? 1.0 : 0.0,
            duration: const Duration(milliseconds: 240),
            curve: Curves.easeOutCubic,
            child: AnimatedScale(
              scale: isActive ? 1.0 : 0.975,
              duration: const Duration(milliseconds: 280),
              curve: Curves.easeOutCubic,
              child: TickerMode(
                enabled: isActive,
                child: children[i],
              ),
            ),
          ),
        );
      }),
    );
  }
}

/// Modern breathing glass loader with expanding sonar halo + spinning ring.
class DaydreamPulseLoader extends StatefulWidget {
  final String? message;
  final Color? color;
  final double size;

  const DaydreamPulseLoader({
    super.key,
    this.message,
    this.color,
    this.size = 54,
  });

  @override
  State<DaydreamPulseLoader> createState() => _DaydreamPulseLoaderState();
}

class _DaydreamPulseLoaderState extends State<DaydreamPulseLoader>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final accent = widget.color ?? AppTheme.primary;
    final dark = AppTheme.isDark(context);

    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          AnimatedBuilder(
            animation: _ctrl,
            builder: (context, child) {
              final pulse = 0.92 + (_ctrl.value * 0.16);
              return Stack(
                alignment: Alignment.center,
                children: [
                  Transform.scale(
                    scale: pulse + 0.12,
                    child: Container(
                      width: widget.size + 18,
                      height: widget.size + 18,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: accent.withOpacity(0.14 * (1 - _ctrl.value * 0.5)),
                      ),
                    ),
                  ),
                  ClipOval(
                    child: BackdropFilter(
                      filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
                      child: Container(
                        width: widget.size,
                        height: widget.size,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: dark
                              ? Colors.white.withOpacity(0.10)
                              : Colors.white.withOpacity(0.55),
                          border: Border.all(
                            color: Colors.white.withOpacity(dark ? 0.18 : 0.75),
                          ),
                        ),
                        padding: const EdgeInsets.all(13),
                        child: CircularProgressIndicator(
                          strokeWidth: 2.5,
                          color: accent,
                        ),
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
          if (widget.message != null) ...[
            const SizedBox(height: 14),
            Text(
              widget.message!,
              style: AppTheme.bodySm(context),
            ),
          ],
        ],
      ),
    );
  }
}

/// Pulsing live sonar dot for active classroom sessions.
class PulsingLiveDot extends StatefulWidget {
  final Color color;
  final double size;

  const PulsingLiveDot({
    super.key,
    this.color = AppTheme.presentGreen,
    this.size = 8,
  });

  @override
  State<PulsingLiveDot> createState() => _PulsingLiveDotState();
}

class _PulsingLiveDotState extends State<PulsingLiveDot>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: widget.size * 2.2,
      height: widget.size * 2.2,
      child: AnimatedBuilder(
        animation: _ctrl,
        builder: (context, _) {
          return Stack(
            alignment: Alignment.center,
            children: [
              Transform.scale(
                scale: 1.0 + _ctrl.value * 1.1,
                child: Container(
                  width: widget.size,
                  height: widget.size,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: widget.color.withOpacity((1.0 - _ctrl.value) * 0.45),
                  ),
                ),
              ),
              Container(
                width: widget.size,
                height: widget.size,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: widget.color,
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
