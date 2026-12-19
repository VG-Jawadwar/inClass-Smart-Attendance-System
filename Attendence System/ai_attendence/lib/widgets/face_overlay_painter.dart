import 'package:flutter/material.dart';
import '../config/app_theme.dart';

class FaceOverlayPainter extends CustomPainter {
  final bool isDetected;
  final String directionInstruction;

  FaceOverlayPainter({
    required this.isDetected,
    required this.directionInstruction,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2 - 12);
    final ovalWidth = size.width * 0.64;
    final ovalHeight = size.height * 0.56;

    final rect = Rect.fromCenter(center: center, width: ovalWidth, height: ovalHeight);

    // Dim area outside the face-fit oval so the student clearly sees where to fit their face
    final bgPath = Path()..addRect(Rect.fromLTWH(0, 0, size.width, size.height));
    final ovalPath = Path()..addOval(rect);
    final maskPath = Path.combine(PathOperation.difference, bgPath, ovalPath);
    canvas.drawPath(
      maskPath,
      Paint()..color = Colors.black.withOpacity(0.45),
    );

    final strokeColor = isDetected ? AppTheme.presentGreen : AppTheme.primaryBlue;

    final paint = Paint()
      ..color = strokeColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.5;

    canvas.drawOval(rect, paint);

    // Outer glow guide around the oval
    final guidePaint = Paint()
      ..color = strokeColor.withOpacity(0.45)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;

    canvas.drawOval(rect.inflate(10), guidePaint);
  }

  @override
  bool shouldRepaint(covariant FaceOverlayPainter oldDelegate) {
    return oldDelegate.isDetected != isDetected ||
        oldDelegate.directionInstruction != directionInstruction;
  }
}
