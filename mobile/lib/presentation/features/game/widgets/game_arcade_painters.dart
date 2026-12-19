import 'dart:math' as math;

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

/// Video-style single-track glowing rank bar across all 5 tiers:
/// Dewdrop -> Rainmaker -> Hailstorm -> Cloudburst -> Hurricane.
/// Supports live two-tone XP growth animation (y -> y + x) and clickable tiers.
class VideoRankTrackBar extends StatelessWidget {
  const VideoRankTrackBar({
    super.key,
    required this.rankInfo,
    required this.totalXp,
    this.baseXp,
    this.animatedXp,
    this.xpAnimating = false,
    this.onSelectTier,
  });

  final DropRankProgress rankInfo;
  final int totalXp;
  final int? baseXp;
  final int? animatedXp;
  final bool xpAnimating;
  final ValueChanged<DropRankTier>? onSelectTier;

  static double _visualLadderFraction(int xp) {
    final safeXp = xp < 0 ? 0 : xp;
    final tiers = DropGameEngine.tiers;
    final segments = tiers.length - 1;
    var idx = 0;
    for (var i = 0; i < tiers.length; i++) {
      if (safeXp >= tiers[i].minXp) idx = i;
    }
    final current = tiers[idx];
    final next = idx + 1 < tiers.length ? tiers[idx + 1] : null;
    if (next == null) return 1.0;
    final span = (next.minXp - current.minXp).clamp(1, 100000);
    final fill = ((safeXp - current.minXp) / span).clamp(0.0, 1.0);
    final curved = math.pow(fill, 0.55).toDouble();
    return ((idx + curved) / segments).clamp(0.0, 1.0);
  }

  @override
  Widget build(BuildContext context) {
    final isLight = context.palette.isLight;
    final displayXp = animatedXp ?? totalXp;
    final startXp = baseXp ?? displayXp;
    final gained = (displayXp - startXp).clamp(0, 100000);
    final showGrowthHeader = baseXp != null;
    final basePct = _visualLadderFraction(startXp);
    final livePct = _visualLadderFraction(displayXp);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (showGrowthHeader)
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '${rankInfo.current.name} · $displayXp XP',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: SizeConfig.sp(10.5),
                  fontWeight: FontWeight.w700,
                  color: isLight
                      ? const Color(0xFF64748B)
                      : Colors.white.withValues(alpha: 0.65),
                ),
              ),
              AnimatedScale(
                scale: xpAnimating ? 1.08 : 1.0,
                duration: const Duration(milliseconds: 140),
                child: Container(
                  padding: EdgeInsets.symmetric(
                    horizontal: SizeConfig.w(8),
                    vertical: SizeConfig.h(2.5),
                  ),
                  decoration: BoxDecoration(
                    color: gained > 0
                        ? (isLight
                            ? const Color(0xFFD1FAE5)
                            : const Color(0xFF10B981).withValues(alpha: 0.22))
                        : (isLight
                            ? const Color(0xFFE0F2FE)
                            : Colors.white.withValues(alpha: 0.10)),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    gained > 0
                        ? '$startXp + $gained → $displayXp XP'
                        : (rankInfo.next != null
                            ? '${rankInfo.xpToNext} XP → ${rankInfo.next!.name}'
                            : '🌀 Max'),
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: SizeConfig.sp(10.2),
                      fontWeight: FontWeight.w900,
                      color: gained > 0
                          ? (isLight
                              ? const Color(0xFF047857)
                              : const Color(0xFF6EE7B7))
                          : (isLight
                              ? const Color(0xFF0369A1)
                              : const Color(0xFFBAE6FD)),
                    ),
                  ),
                ),
              ),
            ],
          )
        else
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '${rankInfo.current.emoji} ${rankInfo.current.name} · $displayXp XP',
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
        SizeConfig.verticalSpacer(0.9),
        LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth;
            final liveWidth = (width * livePct).clamp(0.0, width);
            final baseWidth = (width * math.min(basePct, livePct)).clamp(
              0.0,
              width,
            );
            final dotCenter = liveWidth.clamp(7.0, width - 7.0);
            return SizedBox(
              height: SizeConfig.h(16),
              child: Stack(
                alignment: Alignment.centerLeft,
                children: [
                  Container(
                    height: SizeConfig.h(7),
                    decoration: BoxDecoration(
                      color: isLight
                          ? const Color(0xFFCBD5E1)
                          : Colors.white.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    curve: Curves.easeOutCubic,
                    height: SizeConfig.h(7),
                    width: liveWidth,
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [
                          Color(0xFF0EA5E9),
                          Color(0xFF34D399),
                          Color(0xFF67E8F9),
                        ],
                      ),
                      borderRadius: BorderRadius.circular(999),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFF34D399).withValues(alpha: 0.65),
                          blurRadius: 10,
                        ),
                      ],
                    ),
                  ),
                  if (showGrowthHeader && baseWidth > 0)
                    Container(
                      height: SizeConfig.h(7),
                      width: baseWidth,
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [Color(0xFF0284C7), Color(0xFF38BDF8)],
                        ),
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                  AnimatedPositioned(
                    duration: const Duration(milliseconds: 180),
                    curve: Curves.easeOutCubic,
                    left: dotCenter - 7,
                    child: Container(
                      width: 14,
                      height: 14,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        shape: BoxShape.circle,
                        border: isLight
                            ? Border.all(
                                color: showGrowthHeader
                                    ? const Color(0xFF10B981)
                                    : const Color(0xFF0284C7),
                                width: 2,
                              )
                            : null,
                        boxShadow: [
                          BoxShadow(
                            color: const Color(0xFF34D399).withValues(alpha: 0.9),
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
            return Expanded(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: onSelectTier != null ? () => onSelectTier!(tier) : null,
                child: Padding(
                  padding: EdgeInsets.symmetric(vertical: SizeConfig.h(3)),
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
                          fontWeight:
                              isCurrent ? FontWeight.w800 : FontWeight.w600,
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
                                          : Colors.white
                                              .withValues(alpha: 0.82))
                                      : (isLight
                                          ? const Color(0xFF94A3B8)
                                          : Colors.white
                                              .withValues(alpha: 0.40)),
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
                ),
              ),
            );
          }).toList(),
        ),
      ],
    );
  }
}
