import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:daily_drop/core/utils/size_config.dart';
import 'package:daily_drop/domain/entities/game_entity.dart';

/// Ambient rising bokeh micro-bubbles on the deep midnight-ocean backdrop.
class AmbientOceanBubbles extends StatelessWidget {
  const AmbientOceanBubbles({
    super.key,
    required this.animation,
  });

  final Animation<double> animation;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: animation,
        builder: (context, _) => CustomPaint(
          painter: _OceanBubblesPainter(phase: animation.value),
          size: Size.infinite,
        ),
      ),
    );
  }
}

class _OceanBubblesPainter extends CustomPainter {
  _OceanBubblesPainter({required this.phase});

  final double phase;

  static const List<(double x, double r, double offset, double speed)> _seeds = [
    (0.08, 3.0, 0.05, 1.0),
    (0.18, 4.5, 0.38, 0.8),
    (0.28, 2.2, 0.72, 1.2),
    (0.41, 3.8, 0.19, 0.9),
    (0.55, 2.6, 0.61, 1.1),
    (0.68, 5.0, 0.84, 0.75),
    (0.79, 3.2, 0.27, 1.0),
    (0.89, 2.4, 0.51, 1.15),
    (0.14, 2.0, 0.91, 0.95),
    (0.62, 2.8, 0.12, 1.05),
    (0.84, 4.2, 0.66, 0.85),
    (0.34, 3.4, 0.44, 0.92),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..style = PaintingStyle.fill;
    for (final (nx, radius, offset, speed) in _seeds) {
      final t = (phase * speed + offset) % 1.0;
      final y = size.height * (1.06 - t * 1.12);
      final drift = math.sin((t * math.pi * 2) + offset * 8) * 6.0;
      final x = size.width * nx + drift;
      final alpha = (math.sin(t * math.pi).clamp(0.0, 1.0)) * 0.34;
      paint.color = const Color(0xFF7DD3FC).withValues(alpha: alpha);
      canvas.drawCircle(Offset(x, y), radius, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _OceanBubblesPainter oldDelegate) =>
      oldDelegate.phase != phase;
}

enum TeardropVisualState { pending, active, correct, wrong }

/// Glossy 3D-shaded translucent water droplet matching the concept video.
class GlossyTeardropIcon extends StatelessWidget {
  const GlossyTeardropIcon({
    super.key,
    required this.size,
    this.state = TeardropVisualState.correct,
  });

  final double size;
  final TeardropVisualState state;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size * 1.25,
      child: CustomPaint(
        painter: _GlossyTeardropPainter(state: state),
      ),
    );
  }
}

class _GlossyTeardropPainter extends CustomPainter {
  _GlossyTeardropPainter({required this.state});

  final TeardropVisualState state;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final path = Path()
      ..moveTo(w * 0.5, h * 0.04)
      ..cubicTo(w * 0.5, h * 0.04, w * 0.94, h * 0.52, w * 0.94, h * 0.68)
      ..cubicTo(w * 0.94, h * 0.89, w * 0.74, h * 0.98, w * 0.5, h * 0.98)
      ..cubicTo(w * 0.26, h * 0.98, w * 0.06, h * 0.89, w * 0.06, h * 0.68)
      ..cubicTo(w * 0.06, h * 0.52, w * 0.5, h * 0.04, w * 0.5, h * 0.04)
      ..close();

    final colors = switch (state) {
      TeardropVisualState.correct => const [
          Color(0xFFE0F9FF),
          Color(0xFF38BDF8),
          Color(0xFF0284C7),
        ],
      TeardropVisualState.active => const [
          Color(0xFFF0FDFF),
          Color(0xFF67E8F9),
          Color(0xFF0EA5E9),
        ],
      TeardropVisualState.wrong => const [
          Color(0xFFFECDD3),
          Color(0xFFFB7185),
          Color(0xFFE11D48),
        ],
      TeardropVisualState.pending => [
          const Color(0xFF475569).withValues(alpha: 0.55),
          const Color(0xFF334155).withValues(alpha: 0.45),
          const Color(0xFF1E293B).withValues(alpha: 0.55),
        ],
    };

    if (state == TeardropVisualState.correct ||
        state == TeardropVisualState.active) {
      final glowPaint = Paint()
        ..color = const Color(0xFF38BDF8).withValues(alpha: 0.36)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6);
      canvas.drawPath(path, glowPaint);
    }

    final fillPaint = Paint()
      ..shader = RadialGradient(
        center: const Alignment(-0.28, -0.25),
        radius: 0.95,
        colors: colors,
      ).createShader(Rect.fromLTWH(0, 0, w, h));
    canvas.drawPath(path, fillPaint);

    // Translucent rim
    final rimPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * 0.055
      ..color = Colors.white.withValues(
        alpha: state == TeardropVisualState.pending ? 0.14 : 0.45,
      );
    canvas.drawPath(path, rimPaint);

    // Top-left specular gleam
    if (state != TeardropVisualState.pending) {
      final highlightPaint = Paint()
        ..color = Colors.white.withValues(alpha: 0.72);
      canvas.save();
      canvas.translate(w * 0.36, h * 0.56);
      canvas.rotate(-0.32);
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset.zero,
          width: w * 0.18,
          height: h * 0.25,
        ),
        highlightPaint,
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _GlossyTeardropPainter oldDelegate) =>
      oldDelegate.state != state;
}

/// Curved translucent crystal tumbler glass with animated sloshing cyan water
/// and stylized liquid crown splash on Catch.
class CrystalTumblerGlass extends StatelessWidget {
  const CrystalTumblerGlass({
    super.key,
    required this.fillRatio,
    required this.wavePhase,
    this.splashProgress = 0.0,
    this.glowIntensity = 0.55,
    this.width,
    this.height,
  });

  final double fillRatio;
  final double wavePhase;
  final double splashProgress;
  final double glowIntensity;
  final double? width;
  final double? height;

  @override
  Widget build(BuildContext context) {
    final w = width ?? SizeConfig.w(188);
    final h = height ?? SizeConfig.h(126);

    return SizedBox(
      width: w,
      height: h,
      child: CustomPaint(
        painter: _CrystalGlassPainter(
          fillRatio: fillRatio.clamp(0.14, 0.94),
          wavePhase: wavePhase,
          splashProgress: splashProgress.clamp(0.0, 1.0),
          glowIntensity: glowIntensity,
        ),
      ),
    );
  }
}

class _CrystalGlassPainter extends CustomPainter {
  _CrystalGlassPainter({
    required this.fillRatio,
    required this.wavePhase,
    required this.splashProgress,
    required this.glowIntensity,
  });

  final double fillRatio;
  final double wavePhase;
  final double splashProgress;
  final double glowIntensity;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final topY = h * 0.14;
    final bottomY = h * 0.92;
    final leftTop = w * 0.10;
    final rightTop = w * 0.90;
    final leftBottom = w * 0.19;
    final rightBottom = w * 0.81;

    // Soft turquoise glow beneath glass
    final glowRect = Rect.fromCenter(
      center: Offset(w * 0.5, bottomY - h * 0.08),
      width: w * 0.85,
      height: h * 0.42,
    );
    canvas.drawOval(
      glowRect,
      Paint()
        ..color = const Color(0xFF22D3EE).withValues(alpha: 0.24 * glowIntensity)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 18),
    );

    // Outer glass silhouette (curved tumbler)
    final glassPath = Path()
      ..moveTo(leftTop, topY)
      ..lineTo(leftBottom, bottomY - h * 0.12)
      ..quadraticBezierTo(leftBottom, bottomY, leftBottom + w * 0.14, bottomY)
      ..lineTo(rightBottom - w * 0.14, bottomY)
      ..quadraticBezierTo(rightBottom, bottomY, rightBottom, bottomY - h * 0.12)
      ..lineTo(rightTop, topY)
      ..close();

    // Inner liquid clip
    canvas.save();
    canvas.clipPath(glassPath);

    // Glass backing tint
    canvas.drawPath(
      glassPath,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Colors.white.withValues(alpha: 0.07),
            const Color(0xFF0EA5E9).withValues(alpha: 0.10),
          ],
        ).createShader(Rect.fromLTWH(0, topY, w, bottomY - topY)),
    );

    // Animated sloshing liquid
    final usableHeight = (bottomY - topY) * 0.86;
    final surfaceY = bottomY - usableHeight * fillRatio;
    final waveAmp = 4.0 + (splashProgress > 0 ? math.sin(splashProgress * math.pi) * 5.0 : 0.0);

    final liquidPath = Path()..moveTo(0, bottomY + 6);
    const steps = 28;
    for (var i = 0; i <= steps; i++) {
      final t = i / steps;
      final x = w * t;
      final y = surfaceY +
          math.sin(t * math.pi * 2.2 + wavePhase * math.pi * 2) * waveAmp +
          math.cos(t * math.pi * 3.5 - wavePhase * math.pi * 2) * (waveAmp * 0.35);
      liquidPath.lineTo(x, y);
    }
    liquidPath
      ..lineTo(w, bottomY + 6)
      ..close();

    final liquidPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          const Color(0xFF67E8F9).withValues(alpha: 0.88),
          const Color(0xFF06B6D4).withValues(alpha: 0.90),
          const Color(0xFF0284C7).withValues(alpha: 0.94),
        ],
      ).createShader(Rect.fromLTWH(0, surfaceY - 8, w, bottomY - surfaceY + 12));
    canvas.drawPath(liquidPath, liquidPaint);

    // Bright surface meniscus shimmer
    final meniscusPath = Path();
    for (var i = 0; i <= steps; i++) {
      final t = i / steps;
      final x = w * t;
      final y = surfaceY +
          math.sin(t * math.pi * 2.2 + wavePhase * math.pi * 2) * waveAmp;
      if (i == 0) {
        meniscusPath.moveTo(x, y);
      } else {
        meniscusPath.lineTo(x, y);
      }
    }
    canvas.drawPath(
      meniscusPath,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.4
        ..color = const Color(0xFFE0F9FF).withValues(alpha: 0.92),
    );

    // Micro bubbles inside liquid
    final bubblePaint = Paint()..color = Colors.white.withValues(alpha: 0.45);
    for (var i = 0; i < 6; i++) {
      final bt = (wavePhase + i * 0.17) % 1.0;
      final bx = w * (0.28 + (i * 0.095));
      final by = bottomY - (bottomY - surfaceY) * bt;
      if (by > surfaceY + 4) {
        canvas.drawCircle(Offset(bx, by), 1.8 + (i % 3) * 0.7, bubblePaint);
      }
    }

    canvas.restore();

    // Stylized liquid crown splash rising above rim when Catch triggers
    if (splashProgress > 0.01 && splashProgress < 0.99) {
      final arc = math.sin(splashProgress * math.pi);
      final crownPaint = Paint()
        ..color = const Color(0xFF67E8F9).withValues(alpha: 0.85 * arc)
        ..style = PaintingStyle.fill;
      final cx = w * 0.5;
      final baseY = math.min(surfaceY, topY + h * 0.18);

      for (final angle in const [-0.95, -0.5, 0.0, 0.5, 0.95]) {
        final dist = (14.0 + (1 - angle.abs()) * 16.0) * arc;
        final dx = cx + math.sin(angle) * (w * 0.24) * splashProgress;
        final dy = baseY - dist;
        canvas.drawCircle(Offset(dx, dy), 3.6 * arc + 1.2, crownPaint);
      }

      // Crown wave arc
      final crownPath = Path()
        ..moveTo(cx - w * 0.22 * arc, baseY)
        ..quadraticBezierTo(cx - w * 0.12 * arc, baseY - 22 * arc, cx, baseY - 12 * arc)
        ..quadraticBezierTo(cx + w * 0.12 * arc, baseY - 22 * arc, cx + w * 0.22 * arc, baseY);
      canvas.drawPath(
        crownPath,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.6
          ..strokeCap = StrokeCap.round
          ..color = const Color(0xFFE0F9FF).withValues(alpha: 0.9 * arc),
      );
    }

    // Thick crystal base reflection
    canvas.drawArc(
      Rect.fromLTRB(
        leftBottom + w * 0.03,
        bottomY - h * 0.13,
        rightBottom - w * 0.03,
        bottomY - h * 0.01,
      ),
      0.18,
      math.pi - 0.36,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.2
        ..strokeCap = StrokeCap.round
        ..color = Colors.white.withValues(alpha: 0.34),
    );

    // Outer crystal rim stroke
    canvas.drawPath(
      glassPath,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..color = Colors.white.withValues(alpha: 0.42),
    );

    // Top oval glass opening rim
    canvas.drawOval(
      Rect.fromLTRB(leftTop, topY - 5, rightTop, topY + 7),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..color = Colors.white.withValues(alpha: 0.50),
    );

    // Vertical left specular glass highlight
    canvas.drawLine(
      Offset(leftTop + w * 0.07, topY + h * 0.11),
      Offset(leftBottom + w * 0.05, bottomY - h * 0.16),
      Paint()
        ..strokeWidth = 3.2
        ..strokeCap = StrokeCap.round
        ..color = Colors.white.withValues(alpha: 0.28),
    );

    // Subtle right highlight
    canvas.drawLine(
      Offset(rightTop - w * 0.06, topY + h * 0.14),
      Offset(rightBottom - w * 0.05, bottomY - h * 0.22),
      Paint()
        ..strokeWidth = 1.8
        ..strokeCap = StrokeCap.round
        ..color = Colors.white.withValues(alpha: 0.16),
    );
  }

  @override
  bool shouldRepaint(covariant _CrystalGlassPainter oldDelegate) =>
      oldDelegate.fillRatio != fillRatio ||
      oldDelegate.wavePhase != wavePhase ||
      oldDelegate.splashProgress != splashProgress ||
      oldDelegate.glowIntensity != glowIntensity;
}

/// 16-ray sparkling violet/pink/gold starburst explosion for Pop ("MYTH BUSTED").
class MythBustedBurst extends StatelessWidget {
  const MythBustedBurst({
    super.key,
    required this.progress,
    this.size = 150,
  });

  final double progress;
  final double size;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: SizedBox(
        width: size,
        height: size,
        child: CustomPaint(
          painter: _StarburstPainter(progress: progress.clamp(0.0, 1.0)),
        ),
      ),
    );
  }
}

class _StarburstPainter extends CustomPainter {
  _StarburstPainter({required this.progress});

  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    if (progress <= 0.01) return;
    final center = Offset(size.width / 2, size.height / 2);
    final maxR = size.width * 0.48;
    final fade = (1.0 - (progress * 0.72)).clamp(0.0, 1.0);

    // Soft radial violet-pink core flash
    canvas.drawCircle(
      center,
      maxR * (0.35 + progress * 0.45),
      Paint()
        ..shader = RadialGradient(
          colors: [
            const Color(0xFFFDE68A).withValues(alpha: 0.55 * fade),
            const Color(0xFFF472B6).withValues(alpha: 0.36 * fade),
            const Color(0xFFA855F7).withValues(alpha: 0.0),
          ],
        ).createShader(Rect.fromCircle(center: center, radius: maxR)),
    );

    const rayCount = 16;
    const palette = [
      Color(0xFFF472B6),
      Color(0xFFC084FC),
      Color(0xFFFBBF24),
      Color(0xFF38BDF8),
    ];

    for (var i = 0; i < rayCount; i++) {
      final angle = (i / rayCount) * math.pi * 2;
      final isMajor = i % 2 == 0;
      final inner = maxR * (0.18 + progress * 0.24);
      final outer = maxR * ((isMajor ? 0.55 : 0.40) + progress * 0.45);
      final p1 = center + Offset(math.cos(angle) * inner, math.sin(angle) * inner);
      final p2 = center + Offset(math.cos(angle) * outer, math.sin(angle) * outer);

      canvas.drawLine(
        p1,
        p2,
        Paint()
          ..color = palette[i % palette.length].withValues(alpha: 0.92 * fade)
          ..strokeWidth = isMajor ? 3.0 : 1.8
          ..strokeCap = StrokeCap.round,
      );

      // Sparkle tip dot
      if (isMajor) {
        final dotPos = center +
            Offset(
              math.cos(angle) * (outer + 6),
              math.sin(angle) * (outer + 6),
            );
        canvas.drawCircle(
          dotPos,
          2.2 * fade + 0.6,
          Paint()..color = const Color(0xFFFEF08A).withValues(alpha: fade),
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _StarburstPainter oldDelegate) =>
      oldDelegate.progress != progress;
}

/// Video-style single-track glowing white-dot rank bar across all 5 tiers:
/// Dewdrop -> Rainmaker -> Hailstorm -> Cloudburst -> Hurricane.
class VideoRankTrackBar extends StatelessWidget {
  const VideoRankTrackBar({
    super.key,
    required this.rankInfo,
    required this.totalXp,
  });

  final DropRankProgress rankInfo;
  final int totalXp;

  @override
  Widget build(BuildContext context) {
    final pct = rankInfo.overallProgress.clamp(0.04, 1.0);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              '${rankInfo.current.emoji} ${rankInfo.current.name} · $totalXp XP',
              style: GoogleFonts.plusJakartaSans(
                fontSize: SizeConfig.sp(11.5),
                fontWeight: FontWeight.w700,
                color: Colors.white,
              ),
            ),
            Text(
              rankInfo.next != null
                  ? '${rankInfo.xpToNext} XP → ${rankInfo.next!.name}'
                  : '🌀 Max Rank',
              style: GoogleFonts.plusJakartaSans(
                fontSize: SizeConfig.sp(10.5),
                fontWeight: FontWeight.w600,
                color: const Color(0xFF7DD3FC),
              ),
            ),
          ],
        ),
        SizeConfig.verticalSpacer(1.0),
        LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth;
            final dotCenter = (width * pct).clamp(7.0, width - 7.0);
            return SizedBox(
              height: SizeConfig.h(16),
              child: Stack(
                alignment: Alignment.centerLeft,
                children: [
                  Container(
                    height: SizeConfig.h(6),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                  Container(
                    height: SizeConfig.h(6),
                    width: dotCenter,
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [
                          Color(0xFF0EA5E9),
                          Color(0xFF38BDF8),
                          Color(0xFF67E8F9),
                        ],
                      ),
                      borderRadius: BorderRadius.circular(999),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFF38BDF8).withValues(alpha: 0.55),
                          blurRadius: 8,
                        ),
                      ],
                    ),
                  ),
                  Positioned(
                    left: dotCenter - 7,
                    child: Container(
                      width: 14,
                      height: 14,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: const Color(0xFF67E8F9).withValues(alpha: 0.9),
                            blurRadius: 10,
                            spreadRadius: 2,
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
        SizeConfig.verticalSpacer(0.6),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: DropGameEngine.tiers.map((tier) {
            final isCurrent = tier.id == rankInfo.current.id;
            final reached = totalXp >= tier.minXp;
            return Flexible(
              child: Column(
                children: [
                  Text(
                    tier.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: SizeConfig.sp(9.2),
                      fontWeight: isCurrent ? FontWeight.w800 : FontWeight.w600,
                      color: isCurrent
                          ? const Color(0xFF67E8F9)
                          : reached
                              ? Colors.white.withValues(alpha: 0.82)
                              : Colors.white.withValues(alpha: 0.40),
                    ),
                  ),
                  Text(
                    '${tier.minXp}',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: SizeConfig.sp(8.2),
                      color: Colors.white.withValues(alpha: 0.36),
                    ),
                  ),
                ],
              ),
            );
          }).toList(),
        ),
      ],
    );
  }
}
