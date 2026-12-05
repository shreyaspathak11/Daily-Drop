import 'package:flutter/material.dart';

class AuthDotMatrixBackdrop extends StatelessWidget {
  const AuthDotMatrixBackdrop({super.key, required this.isLight});

  final bool isLight;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _DotMatrixBackdropPainter(isLight: isLight),
    );
  }
}

class _DotMatrixBackdropPainter extends CustomPainter {
  const _DotMatrixBackdropPainter({required this.isLight});

  final bool isLight;

  @override
  void paint(Canvas canvas, Size size) {
    final dotPaint = Paint()
      ..color = (isLight ? const Color(0xFF64748B) : Colors.white)
          .withValues(alpha: isLight ? 0.11 : 0.06);
    const spacing = 24.0;
    for (double y = 14; y < size.height; y += spacing) {
      for (double x = 14; x < size.width; x += spacing) {
        canvas.drawCircle(Offset(x, y), 1.0, dotPaint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DotMatrixBackdropPainter oldDelegate) =>
      oldDelegate.isLight != isLight;
}
