import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:daily_drop/core/theme/app_theme.dart';

/// 120fps CustomPainter falling liquid droplet with concentric splash ripples.
class DropLoader extends StatefulWidget {
  const DropLoader({
    super.key,
    this.label,
    this.compact = false,
    this.size,
  });

  final String? label;
  final bool compact;
  final double? size;

  @override
  State<DropLoader> createState() => _DropLoaderState();
}

class _DropLoaderState extends State<DropLoader>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1350),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final size = widget.size ?? (widget.compact ? 48.0 : 88.0);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          width: size,
          height: size,
          child: AnimatedBuilder(
            animation: _controller,
            builder: (context, _) {
              return CustomPaint(
                painter: _LiquidDropPainter(
                  progress: _controller.value,
                  isLight: palette.isLight,
                ),
              );
            },
          ),
        ),
        if (widget.label != null) ...[
          SizedBox(height: widget.compact ? 6 : 12),
          Text(
            widget.label!,
            style: GoogleFonts.plusJakartaSans(
              fontSize: widget.compact ? 12 : 14,
              fontWeight: FontWeight.w600,
              color: palette.textSecondary,
            ),
          ),
        ],
      ],
    );
  }
}

class _LiquidDropPainter extends CustomPainter {
  _LiquidDropPainter({
    required this.progress,
    required this.isLight,
  });

  final double progress;
  final bool isLight;

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2;
    final impactY = size.height * 0.74;

    // 1. Concentric expanding ripples after impact (t = 0.62..1.0)
    _drawRipple(canvas, cx, impactY, size.width, progress, 0.62, 1.0, 2.0,
        isLight ? const Color(0xFF0EA5E9) : const Color(0xFF38BDF8));
    _drawRipple(canvas, cx, impactY, size.width, progress, 0.72, 1.0, 1.4,
        const Color(0xFF6366F1));

    // 2. Falling liquid droplet (t = 0.0..0.76)
    if (progress <= 0.80) {
      double y;
      double scaleX = 1.0;
      double scaleY = 1.0;
      double opacity = 1.0;

      if (progress < 0.14) {
        final t = progress / 0.14;
        opacity = t;
        y = size.height * (0.08 + 0.08 * t);
        scaleX = 0.85 + 0.05 * t;
        scaleY = 1.12;
      } else if (progress < 0.62) {
        final t = (progress - 0.14) / 0.48;
        final gravity = t * t;
        y = size.height * 0.16 + (impactY - size.height * 0.16) * gravity;
        scaleX = 0.88 - 0.06 * gravity;
        scaleY = 1.12 + 0.12 * gravity;
      } else {
        final t = (progress - 0.62) / 0.18;
        y = impactY + 2 * t;
        scaleX = 0.82 + 0.72 * t;
        scaleY = math.max(0.15, 1.24 - 1.05 * t);
        opacity = (1.0 - t).clamp(0.0, 1.0);
      }

      canvas.save();
      canvas.translate(cx, y);
      canvas.scale(scaleX, scaleY);

      final r = size.width * 0.17;
      final dropPath = Path()
        ..moveTo(0, -r * 1.55)
        ..cubicTo(r * 0.9, -r * 0.3, r, r * 0.35, r, r * 0.75)
        ..arcToPoint(
          Offset(-r, r * 0.75),
          radius: Radius.circular(r),
          clockwise: true,
        )
        ..cubicTo(-r, r * 0.35, -r * 0.9, -r * 0.3, 0, -r * 1.55)
        ..close();

      final rect = Rect.fromCenter(center: Offset.zero, width: r * 2.2, height: r * 3.2);
      final paint = Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            (isLight ? const Color(0xFF0284C7) : const Color(0xFF38BDF8))
                .withValues(alpha: opacity),
            const Color(0xFF6366F1).withValues(alpha: opacity),
          ],
        ).createShader(rect);

      canvas.drawPath(dropPath, paint);

      // Gloss highlight inside droplet
      final glossPaint = Paint()
        ..color = Colors.white.withValues(alpha: 0.45 * opacity);
      canvas.save();
      canvas.translate(-r * 0.28, r * 0.35);
      canvas.rotate(-0.32);
      canvas.drawOval(
        Rect.fromCenter(center: Offset.zero, width: r * 0.34, height: r * 0.68),
        glossPaint,
      );
      canvas.restore();
      canvas.restore();
    }
  }

  void _drawRipple(
    Canvas canvas,
    double cx,
    double cy,
    double stageWidth,
    double progress,
    double start,
    double end,
    double strokeWidth,
    Color color,
  ) {
    if (progress < start || progress > end) return;
    final t = ((progress - start) / (end - start)).clamp(0.0, 1.0);
    final eased = Curves.easeOutCubic.transform(t);
    final rx = stageWidth * (0.10 + 0.36 * eased);
    final ry = rx * 0.32;
    final alpha = (1.0 - t) * 0.85;

    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..color = color.withValues(alpha: alpha);

    canvas.drawOval(
      Rect.fromCenter(center: Offset(cx, cy), width: rx * 2, height: ry * 2),
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant _LiquidDropPainter oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.isLight != isLight;
}

