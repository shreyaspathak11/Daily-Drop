import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:daily_drop/core/theme/app_theme.dart';

/// 120fps CustomPainter water-drop & multi-ring surface ripple loader
/// inspired by Adib Behjat's CodePen (abehjat/oXMENv).
class DropLoader extends StatefulWidget {
  const DropLoader({
    super.key,
    this.label,
    this.sublabel,
    this.compact = false,
    this.size,
  });

  final String? label;
  final String? sublabel;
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
      duration: const Duration(milliseconds: 1450),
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
    final size = widget.size ?? (widget.compact ? 50.0 : 92.0);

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
                painter: _WaterDropRipplePainter(
                  progress: _controller.value,
                  isLight: palette.isLight,
                  compact: widget.compact,
                ),
              );
            },
          ),
        ),
        if (widget.label != null) ...[
          SizedBox(height: widget.compact ? 6 : 12),
          Text(
            widget.label!,
            textAlign: TextAlign.center,
            style: GoogleFonts.plusJakartaSans(
              fontSize: widget.compact ? 12 : 14,
              fontWeight: FontWeight.w700,
              color: palette.textPrimary,
            ),
          ),
        ],
        if (widget.sublabel != null && !widget.compact) ...[
          const SizedBox(height: 4),
          Text(
            widget.sublabel!,
            textAlign: TextAlign.center,
            style: GoogleFonts.plusJakartaSans(
              fontSize: 12,
              color: palette.textMuted,
            ),
          ),
        ],
      ],
    );
  }
}

class _WaterDropRipplePainter extends CustomPainter {
  _WaterDropRipplePainter({
    required this.progress,
    required this.isLight,
    required this.compact,
  });

  final double progress;
  final bool isLight;
  final bool compact;

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2;
    final impactY = size.height * 0.74;

    // 1. Three concentric expanding surface ripples after impact
    _drawRipple(
      canvas,
      cx,
      impactY,
      size.width,
      progress,
      0.56,
      0.98,
      2.3,
      isLight ? const Color(0xFF0284C7) : const Color(0xFF38BDF8),
    );
    _drawRipple(
      canvas,
      cx,
      impactY,
      size.width,
      progress,
      0.66,
      1.0,
      1.6,
      const Color(0xFF6366F1),
    );
    _drawRipple(
      canvas,
      cx,
      impactY,
      size.width,
      progress,
      0.75,
      1.0,
      1.0,
      const Color(0xFF8B5CF6),
    );

    // 2. Micro splash beads popping outward on impact
    if (!compact && progress >= 0.58 && progress <= 0.92) {
      final t = ((progress - 0.58) / 0.34).clamp(0.0, 1.0);
      final alpha = math.sin(t * math.pi).clamp(0.0, 1.0);
      final dx = size.width * 0.24 * t;
      final dy = -size.height * 0.16 * math.sin(t * math.pi);
      final beadRadius = size.width * 0.032 * (1.0 - 0.4 * t);
      final beadPaint = Paint()
        ..color = (isLight ? const Color(0xFF0EA5E9) : const Color(0xFF38BDF8))
            .withValues(alpha: alpha);
      canvas.drawCircle(Offset(cx - dx, impactY + dy), beadRadius, beadPaint);
      canvas.drawCircle(Offset(cx + dx, impactY + dy), beadRadius, beadPaint);
    }

    // 3. Falling liquid teardrop with gravity stretch + surface squash
    if (progress <= 0.74) {
      double y;
      double scaleX = 1.0;
      double scaleY = 1.0;
      double opacity = 1.0;

      if (progress < 0.14) {
        final t = progress / 0.14;
        opacity = t;
        y = size.height * (0.08 + 0.08 * t);
        scaleX = 0.80 + 0.10 * t;
        scaleY = 1.08;
      } else if (progress < 0.58) {
        final t = (progress - 0.14) / 0.44;
        final gravity = t * t;
        y = size.height * 0.16 + (impactY - size.height * 0.16) * gravity;
        scaleX = 0.90 - 0.09 * gravity;
        scaleY = 1.08 + 0.18 * gravity;
      } else {
        final t = (progress - 0.58) / 0.16;
        y = impactY + 2 * t;
        scaleX = 0.81 + 0.76 * t;
        scaleY = math.max(0.14, 1.26 - 1.12 * t);
        opacity = (1.0 - t).clamp(0.0, 1.0);
      }

      canvas.save();
      canvas.translate(cx, y);
      canvas.scale(scaleX, scaleY);

      final r = size.width * 0.165;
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

      final rect =
          Rect.fromCenter(center: Offset.zero, width: r * 2.2, height: r * 3.2);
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

      final glossPaint = Paint()
        ..color = Colors.white.withValues(alpha: 0.48 * opacity);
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
    final rx = stageWidth * (0.09 + 0.39 * eased);
    final ry = rx * 0.32;
    final alpha = (1.0 - t) * 0.9;

    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth * (1.0 - 0.55 * t)
      ..color = color.withValues(alpha: alpha);

    canvas.drawOval(
      Rect.fromCenter(center: Offset(cx, cy), width: rx * 2, height: ry * 2),
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant _WaterDropRipplePainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.isLight != isLight ||
      oldDelegate.compact != compact;
}
