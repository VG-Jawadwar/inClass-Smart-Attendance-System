import 'dart:math';
import 'package:flutter/material.dart';
import '../config/app_theme.dart';

class AttendanceChart extends StatelessWidget {
  final double percentage;
  final int presentCount;
  final int absentCount;
  final int totalClasses;
  final double size;

  const AttendanceChart({
    super.key,
    required this.percentage,
    required this.presentCount,
    required this.absentCount,
    required this.totalClasses,
    this.size = 140,
  });

  @override
  Widget build(BuildContext context) {
    final dark = AppTheme.isDark(context);
    Color ringColor = AppTheme.primary;
    if (percentage < 75 && totalClasses > 0) {
      ringColor = AppTheme.error;
    } else if (percentage >= 85) {
      ringColor = dark ? const Color(0xFF5AD09B) : AppTheme.presentGreen;
    }

    final trackColor = dark
        ? Colors.white.withOpacity(0.10)
        : Colors.white.withOpacity(0.65);

    final targetFraction = (percentage / 100.0).clamp(0.0, 1.0);

    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0.0, end: targetFraction),
      duration: const Duration(milliseconds: 900),
      curve: Curves.easeOutCubic,
      builder: (context, animatedFraction, _) {
        final animatedPct = (animatedFraction * 100.0).clamp(0.0, 100.0);
        return Stack(
          alignment: Alignment.center,
          children: [
            SizedBox(
              width: size,
              height: size,
              child: CustomPaint(
                painter: _RingPainter(
                  percentage: animatedFraction,
                  ringColor: ringColor,
                  backgroundColor: trackColor,
                ),
              ),
            ),
            Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  "${animatedPct.toStringAsFixed(0)}%",
                  style: AppTheme.displayMd(context).copyWith(
                    fontSize: size * 0.25,
                    fontWeight: FontWeight.w300,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  "OVERALL",
                  style: AppTheme.labelUppercase(context).copyWith(fontSize: 9),
                ),
              ],
            ),
          ],
        );
      },
    );
  }
}

class _RingPainter extends CustomPainter {
  final double percentage;
  final Color ringColor;
  final Color backgroundColor;

  _RingPainter({
    required this.percentage,
    required this.ringColor,
    required this.backgroundColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final strokeWidth = size.width * 0.075;
    final radius = (size.width - strokeWidth) / 2;

    final bgPaint = Paint()
      ..color = backgroundColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth;

    final progressPaint = Paint()
      ..color = ringColor
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = strokeWidth;

    canvas.drawCircle(center, radius, bgPaint);

    if (percentage > 0) {
      final sweepAngle = 2 * pi * percentage;
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        -pi / 2,
        sweepAngle,
        false,
        progressPaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _RingPainter oldDelegate) {
    return oldDelegate.percentage != percentage ||
        oldDelegate.ringColor != ringColor ||
        oldDelegate.backgroundColor != backgroundColor;
  }
}
