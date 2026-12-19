import 'dart:math' as math;
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:google_fonts/google_fonts.dart';
import '../config/app_theme.dart';

class FloatingNavItem {
  final IconData icon;
  final IconData activeIcon;
  final String label;

  const FloatingNavItem({
    required this.icon,
    required this.activeIcon,
    required this.label,
  });
}

/// Liquid Glass floating capsule tab bar (`GlassTabBar` style) aligned with
/// the Daydream design tokens (`AppTheme.primary`, `Plus Jakarta Sans`).
class FloatingBottomNavBar extends StatefulWidget {
  final int currentIndex;
  final ValueChanged<int> onTap;
  final List<FloatingNavItem> items;

  const FloatingBottomNavBar({
    super.key,
    required this.currentIndex,
    required this.onTap,
    required this.items,
  });

  @override
  State<FloatingBottomNavBar> createState() => _FloatingBottomNavBarState();
}

class _FloatingBottomNavBarState extends State<FloatingBottomNavBar>
    with TickerProviderStateMixin {
  late final AnimationController _lensController;
  late final AnimationController _liftController;

  double _lensX = 0.0;
  double _lensVelocity = 0.0;
  double _tabWidth = 0.0;
  bool _isDragging = false;
  int? _pressedIndex;

  static const _springDesc = SpringDescription(
    mass: 1.0,
    stiffness: 380.0,
    damping: 26.0,
  );

  @override
  void initState() {
    super.initState();
    _lensController = AnimationController.unbounded(vsync: this)
      ..addListener(() {
        setState(() {
          _lensX = _lensController.value;
          _lensVelocity = _lensController.velocity;
        });
      });

    _liftController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 160),
      reverseDuration: const Duration(milliseconds: 220),
    )..addListener(() => setState(() {}));
  }

  @override
  void didUpdateWidget(covariant FloatingBottomNavBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.currentIndex != widget.currentIndex &&
        !_isDragging &&
        _tabWidth > 0) {
      _animateLensTo(widget.currentIndex * _tabWidth);
    }
  }

  @override
  void dispose() {
    _lensController.dispose();
    _liftController.dispose();
    super.dispose();
  }

  void _animateLensTo(double targetX, {double velocity = 0.0}) {
    final sim = SpringSimulation(_springDesc, _lensX, targetX, velocity);
    _lensController.animateWith(sim);
  }

  int _nearestTabIndex(double centerX) {
    if (widget.items.isEmpty || _tabWidth <= 0) return 0;
    final raw = (centerX / _tabWidth).floor();
    return raw.clamp(0, widget.items.length - 1);
  }

  void _onDragStart(DragStartDetails details) {
    if (_tabWidth <= 0 || widget.items.isEmpty) return;
    _lensController.stop();
    setState(() {
      _isDragging = true;
    });
    _liftController.forward();
  }

  void _onDragUpdate(DragUpdateDetails details) {
    if (!_isDragging || _tabWidth <= 0) return;
    final maxX = (widget.items.length - 1) * _tabWidth;
    var nextX = _lensX + details.delta.dx;
    if (nextX < 0) {
      nextX *= 0.3;
    } else if (nextX > maxX) {
      nextX = maxX + (nextX - maxX) * 0.3;
    }
    setState(() {
      _lensX = nextX;
      _lensVelocity = (details.primaryDelta ?? 0) * 60.0;
    });
  }

  void _onDragEnd(DragEndDetails details) {
    if (!_isDragging || _tabWidth <= 0) return;
    final vx = details.velocity.pixelsPerSecond.dx;
    final projectedCenter = _lensX + _tabWidth / 2 + vx * 0.06;
    final targetIndex = _nearestTabIndex(projectedCenter);

    setState(() {
      _isDragging = false;
      _lensVelocity = 0.0;
    });
    _liftController.reverse();
    _animateLensTo(targetIndex * _tabWidth, velocity: vx * 0.35);

    if (targetIndex != widget.currentIndex) {
      widget.onTap(targetIndex);
    }
  }

  void _onDragCancel() {
    if (!_isDragging) return;
    setState(() {
      _isDragging = false;
      _lensVelocity = 0.0;
    });
    _liftController.reverse();
    if (_tabWidth > 0) {
      _animateLensTo(widget.currentIndex * _tabWidth);
    }
  }

  @override
  Widget build(BuildContext context) {
    final dark = AppTheme.isDark(context);
    final count = widget.items.length;

    final slabFill = dark
        ? const Color(0xFF1E1E24).withOpacity(0.46)
        : Colors.white.withOpacity(0.32);

    final lensRestingFill = dark
        ? Colors.white.withOpacity(0.14)
        : const Color(0xFF0B0B0F).withOpacity(0.07);
    final lensDragFill = dark
        ? Colors.white.withOpacity(0.20)
        : Colors.white.withOpacity(0.36);

    final activeColor = AppTheme.primary;
    final inactiveColor = dark
        ? const Color(0xFFF2F2F7).withOpacity(0.72)
        : AppTheme.onSurface.withOpacity(0.72);

    final lift = _liftController.value;
    final stretch = _isDragging
        ? 0.0
        : math.min(0.24, _lensVelocity.abs() * 0.00022);
    final scaleX = 1.0 + stretch + lift * 0.06;
    final scaleY = 1.0 - stretch * 0.45 + lift * 0.06;

    return Container(
      color: Colors.transparent,
      child: SafeArea(
        top: false,
        left: false,
        right: false,
        bottom: true,
        child: Container(
          margin: const EdgeInsets.fromLTRB(24, 0, 24, 16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppTheme.radiusPill),
            boxShadow: [
              BoxShadow(
                color: dark
                    ? Colors.black.withOpacity(0.55)
                    : AppTheme.primary.withOpacity(0.18),
                blurRadius: 32,
                offset: const Offset(0, 12),
                spreadRadius: -8,
              ),
              BoxShadow(
                color: dark
                    ? Colors.black.withOpacity(0.28)
                    : const Color(0xFF0A0A14).withOpacity(0.08),
                blurRadius: 6,
                offset: const Offset(0, 2),
                spreadRadius: -1,
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(AppTheme.radiusPill),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 22, sigmaY: 22),
              child: CustomPaint(
                foregroundPainter: _SpecularRimPainter(dark: dark),
                child: Container(
                  height: 64,
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: slabFill,
                    borderRadius: BorderRadius.circular(AppTheme.radiusPill),
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: dark
                          ? [
                              Colors.white.withOpacity(0.08),
                              Colors.white.withOpacity(0.01),
                            ]
                          : [
                              Colors.white.withOpacity(0.42),
                              Colors.white.withOpacity(0.16),
                            ],
                    ),
                  ),
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final totalW = constraints.maxWidth;
                      final slotW = count > 0 ? totalW / count : 0.0;
                      if (_tabWidth != slotW) {
                        _tabWidth = slotW;
                        if (!_isDragging && !_lensController.isAnimating) {
                          _lensX = widget.currentIndex * slotW;
                        }
                      }

                      return GestureDetector(
                        behavior: HitTestBehavior.translucent,
                        onHorizontalDragStart: _onDragStart,
                        onHorizontalDragUpdate: _onDragUpdate,
                        onHorizontalDragEnd: _onDragEnd,
                        onHorizontalDragCancel: _onDragCancel,
                        child: Stack(
                          clipBehavior: Clip.none,
                          children: [
                            // Liquid Glass Lens Pill
                            if (count > 0 && slotW > 0)
                              Positioned(
                                left: _lensX,
                                top: 0,
                                bottom: 0,
                                width: slotW,
                                child: Transform.scale(
                                  scaleX: scaleX,
                                  scaleY: scaleY,
                                  child: AnimatedContainer(
                                    duration: const Duration(milliseconds: 140),
                                    decoration: BoxDecoration(
                                      color: _isDragging
                                          ? lensDragFill
                                          : lensRestingFill,
                                      borderRadius: BorderRadius.circular(
                                          AppTheme.radiusPill),
                                      border: Border.all(
                                        color: _isDragging
                                            ? Colors.white.withOpacity(
                                                dark ? 0.55 : 0.80)
                                            : Colors.white.withOpacity(
                                                dark ? 0.16 : 0.45),
                                        width: 0.8,
                                      ),
                                      boxShadow: _isDragging
                                          ? [
                                              BoxShadow(
                                                color: Colors.black
                                                    .withOpacity(0.18),
                                                blurRadius: 16,
                                                offset: const Offset(0, 6),
                                                spreadRadius: -4,
                                              ),
                                            ]
                                          : null,
                                    ),
                                  ),
                                ),
                              ),

                            // Tab Slots
                            Row(
                              children: List.generate(count, (index) {
                                final isSelected = index == widget.currentIndex;
                                final isPressed = _pressedIndex == index;
                                final item = widget.items[index];

                                return Expanded(
                                  child: GestureDetector(
                                    onTapDown: (_) =>
                                        setState(() => _pressedIndex = index),
                                    onTapUp: (_) {
                                      setState(() => _pressedIndex = null);
                                      widget.onTap(index);
                                    },
                                    onTapCancel: () =>
                                        setState(() => _pressedIndex = null),
                                    behavior: HitTestBehavior.opaque,
                                    child: AnimatedScale(
                                      scale: isPressed ? 0.94 : 1.0,
                                      duration:
                                          const Duration(milliseconds: 120),
                                      curve: Curves.easeOut,
                                      child: Container(
                                        height: double.infinity,
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 6),
                                        child: Column(
                                          mainAxisAlignment:
                                              MainAxisAlignment.center,
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Icon(
                                              item.icon,
                                              size: 22,
                                              color: isSelected
                                                  ? activeColor
                                                  : inactiveColor,
                                            ),
                                            const SizedBox(height: 3),
                                            Text(
                                              item.label,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style:
                                                  GoogleFonts.plusJakartaSans(
                                                fontSize: 10,
                                                fontWeight: FontWeight.w600,
                                                letterSpacing: 0.1,
                                                height: 1.1,
                                                color: isSelected
                                                    ? activeColor
                                                    : inactiveColor,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                );
                              }),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Paints the directional top-left specular rim + bottom-right counter-light
/// matching the `fd-lg-edge` bevel gradient.
class _SpecularRimPainter extends CustomPainter {
  final bool dark;

  const _SpecularRimPainter({required this.dark});

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final rrect = RRect.fromRectAndRadius(
      rect.deflate(0.6),
      Radius.circular(size.height / 2),
    );

    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.1
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        stops: const [0.0, 0.34, 0.62, 1.0],
        colors: dark
            ? [
                Colors.white.withOpacity(0.55),
                Colors.white.withOpacity(0.08),
                Colors.white.withOpacity(0.08),
                Colors.white.withOpacity(0.28),
              ]
            : [
                Colors.white.withOpacity(0.95),
                Colors.white.withOpacity(0.18),
                Colors.white.withOpacity(0.18),
                Colors.white.withOpacity(0.55),
              ],
      ).createShader(rect);

    canvas.drawRRect(rrect, paint);
  }

  @override
  bool shouldRepaint(covariant _SpecularRimPainter oldDelegate) =>
      oldDelegate.dark != dark;
}
