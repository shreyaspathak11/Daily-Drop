import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:daily_drop/core/theme/app_theme.dart';
import 'package:daily_drop/core/utils/size_config.dart';
import 'package:daily_drop/domain/entities/game_entity.dart';

enum TeardropVisualState { pending, active, correct, wrong }

/// Glossy 3D-shaded translucent water droplet used in the HUD pips & Victory card.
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

    final rimPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * 0.055
      ..color = Colors.white.withValues(
        alpha: state == TeardropVisualState.pending ? 0.14 : 0.45,
      );
    canvas.drawPath(path, rimPaint);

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

/// Storm Identity badge showing who the player is today (Dewdrop -> Hurricane).
class StormIdentityPill extends StatelessWidget {
  const StormIdentityPill({super.key, required this.rankInfo});

  final DropRankProgress rankInfo;

  static String journeyTagline(String rankId) => switch (rankId) {
        'rainmaker' =>
          'Your clouds are gathering — play daily to grow into a 🌀 Hurricane.',
        'hailstorm' =>
          'Serious storm momentum — keep playing daily to reach 🌀 Hurricane!',
        'cloudburst' =>
          'Almost apex power — one final daily surge unlocks 🌀 Hurricane!',
        'hurricane' =>
          'Apex storm unlocked — you rose all the way from 💧 Dewdrop to 🌀 Hurricane!',
        _ =>
          'Every 🌀 Hurricane starts as a single 💧 Dewdrop — play daily to grow your storm.',
      };

  @override
  Widget build(BuildContext context) {
    final isLight = context.palette.isLight;
    final isHurricane = rankInfo.current.id == 'hurricane';

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: SizeConfig.w(12),
        vertical: SizeConfig.h(5),
      ),
      decoration: BoxDecoration(
        color: isLight
            ? const Color(0xFFE0F2FE)
            : const Color(0xFF0EA5E9).withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: isLight
              ? const Color(0xFF7DD3FC)
              : const Color(0xFF38BDF8).withValues(alpha: 0.45),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            '${rankInfo.current.emoji} You\'re a ${rankInfo.current.name}',
            style: GoogleFonts.plusJakartaSans(
              fontSize: SizeConfig.sp(11.2),
              fontWeight: FontWeight.w800,
              color:
                  isLight ? const Color(0xFF0369A1) : const Color(0xFFBAE6FD),
            ),
          ),
          if (!isHurricane) ...[
            SizedBox(width: SizeConfig.w(5)),
            Text(
              '→ 🌀 Hurricane',
              style: GoogleFonts.plusJakartaSans(
                fontSize: SizeConfig.sp(10.5),
                fontWeight: FontWeight.w700,
                color: isLight
                    ? const Color(0xFF4F46E5)
                    : const Color(0xFFA5B4FC),
              ),
            ),
          ],
        ],
      ),
    );
  }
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
    final isLight = context.palette.isLight;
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
                color: isLight ? const Color(0xFF0F172A) : Colors.white,
              ),
            ),
            Text(
              rankInfo.next != null
                  ? '${rankInfo.xpToNext} XP → ${rankInfo.next!.emoji} ${rankInfo.next!.name}'
                  : '🌀 Apex Storm',
              style: GoogleFonts.plusJakartaSans(
                fontSize: SizeConfig.sp(10.5),
                fontWeight: FontWeight.w600,
                color: isLight
                    ? const Color(0xFF0284C7)
                    : const Color(0xFF7DD3FC),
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
                      color: isLight
                          ? const Color(0xFFCBD5E1)
                          : Colors.white.withValues(alpha: 0.12),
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
                          Color(0xFF818CF8),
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
                        border: isLight
                            ? Border.all(
                                color: const Color(0xFF0284C7),
                                width: 2,
                              )
                            : null,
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
        SizeConfig.verticalSpacer(0.7),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: DropGameEngine.tiers.map((tier) {
            final isCurrent = tier.id == rankInfo.current.id;
            final isApex = tier.id == 'hurricane';
            final reached = totalXp >= tier.minXp;
            return Flexible(
              child: Column(
                children: [
                  Text(
                    tier.emoji,
                    style: TextStyle(fontSize: SizeConfig.sp(12.5)),
                  ),
                  SizedBox(height: SizeConfig.h(2)),
                  Text(
                    tier.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: SizeConfig.sp(9.0),
                      fontWeight: isCurrent ? FontWeight.w800 : FontWeight.w600,
                      color: isCurrent
                          ? (isLight
                              ? const Color(0xFF0284C7)
                              : const Color(0xFF67E8F9))
                          : isApex
                              ? (isLight
                                  ? const Color(0xFF4F46E5)
                                  : const Color(0xFFA5B4FC))
                              : reached
                                  ? (isLight
                                      ? const Color(0xFF334155)
                                      : Colors.white.withValues(alpha: 0.82))
                                  : (isLight
                                      ? const Color(0xFF94A3B8)
                                      : Colors.white.withValues(alpha: 0.40)),
                    ),
                  ),
                  Text(
                    '${tier.minXp}',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: SizeConfig.sp(8.0),
                      color: isLight
                          ? const Color(0xFF94A3B8)
                          : Colors.white.withValues(alpha: 0.36),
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
