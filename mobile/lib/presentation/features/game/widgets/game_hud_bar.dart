import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons/lucide_icons.dart';

import 'package:daily_drop/core/theme/app_theme.dart';
import 'package:daily_drop/core/utils/size_config.dart';
import 'package:daily_drop/domain/entities/game_entity.dart';
import 'package:daily_drop/presentation/features/game/widgets/game_arcade_painters.dart';
import 'package:daily_drop/presentation/features/game/widgets/storm_avatar.dart';

/// Single floating frosted-glass HUD bar matching the concept video:
/// [ 🔥 5 ]   💧💧💧💧💧💧   RankName  ×
class GameHudBar extends StatelessWidget {
  const GameHudBar({
    super.key,
    required this.streak,
    required this.totalRounds,
    required this.results,
    required this.activeRoundIdx,
    required this.isPlaying,
    required this.rankName,
    this.rankId = 'dewdrop',
    required this.isMuted,
    required this.onToggleMute,
    required this.onClose,
  });

  final int streak;
  final int totalRounds;
  final List<bool> results;
  final int activeRoundIdx;
  final bool isPlaying;
  final String rankName;
  final String rankId;
  final bool isMuted;
  final VoidCallback onToggleMute;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final isLight = palette.isLight;
    final isAmoled = palette.background == DailyDropColors.amoledBg;

    return Padding(
      padding: EdgeInsets.fromLTRB(
        SizeConfig.w(12),
        SizeConfig.h(12),
        SizeConfig.w(12),
        SizeConfig.h(6),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(999),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
          child: Container(
            padding: EdgeInsets.symmetric(
              horizontal: SizeConfig.w(12),
              vertical: SizeConfig.h(8),
            ),
            decoration: BoxDecoration(
              color: isLight
                  ? Colors.white.withValues(alpha: 0.84)
                  : isAmoled
                      ? DailyDropColors.amoledSurface.withValues(alpha: 0.88)
                      : Colors.white.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(999),
              border: Border.all(
                color: isLight
                    ? const Color(0xFFCBD5E1).withValues(alpha: 0.85)
                    : Colors.white.withValues(alpha: 0.14),
              ),
            ),
            child: Row(
              children: [
                Container(
                  padding: EdgeInsets.symmetric(
                    horizontal: SizeConfig.w(8),
                    vertical: SizeConfig.h(3),
                  ),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: isLight
                          ? [
                              const Color(0xFFFFEDD5),
                              const Color(0xFFFEE2E2),
                            ]
                          : [
                              const Color(0xFFF97316).withValues(alpha: 0.28),
                              const Color(0xFFFB7185).withValues(alpha: 0.16),
                            ],
                    ),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: const Color(0xFFFB923C)
                          .withValues(alpha: isLight ? 0.55 : 0.45),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text('🔥', style: TextStyle(fontSize: SizeConfig.sp(12))),
                      SizedBox(width: SizeConfig.w(3)),
                      Text(
                        '$streak',
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: SizeConfig.sp(12),
                          fontWeight: FontWeight.w800,
                          color: isLight
                              ? const Color(0xFFC2410C)
                              : const Color(0xFFFED7AA),
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: List.generate(totalRounds, (i) {
                      TeardropVisualState pipState = TeardropVisualState.pending;
                      if (i < results.length) {
                        pipState = results[i]
                            ? TeardropVisualState.correct
                            : TeardropVisualState.wrong;
                      } else if (isPlaying && i == activeRoundIdx) {
                        pipState = TeardropVisualState.active;
                      }
                      return Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal:
                              SizeConfig.w(totalRounds > 6 ? 1.1 : 2.2),
                        ),
                        child: GlossyTeardropIcon(
                          size: SizeConfig.r(totalRounds > 6 ? 9.5 : 13),
                          state: pipState,
                        ),
                      );
                    }),
                  ),
                ),
                StormAvatar(
                  rankId: rankId,
                  size: SizeConfig.r(20),
                  animate: false,
                  showAura: false,
                ),
                SizedBox(width: SizeConfig.w(4)),
                Text(
                  rankName,
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: SizeConfig.sp(11.2),
                    fontWeight: FontWeight.w700,
                    color: isLight
                        ? const Color(0xFF0369A1)
                        : const Color(0xFFBAE6FD),
                  ),
                ),
                SizedBox(width: SizeConfig.w(6)),
                GestureDetector(
                  onTap: onToggleMute,
                  child: Container(
                    width: SizeConfig.r(26),
                    height: SizeConfig.r(26),
                    decoration: BoxDecoration(
                      color: isLight
                          ? const Color(0xFFE2E8F0).withValues(alpha: 0.85)
                          : Colors.white.withValues(alpha: 0.10),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      isMuted ? LucideIcons.volumeX : LucideIcons.volume2,
                      size: SizeConfig.r(13.5),
                      color: isMuted
                          ? (isLight
                              ? const Color(0xFF64748B)
                              : Colors.white.withValues(alpha: 0.55))
                          : (isLight
                              ? const Color(0xFF0284C7)
                              : const Color(0xFF38BDF8)),
                    ),
                  ),
                ),
                SizedBox(width: SizeConfig.w(5)),
                GestureDetector(
                  onTap: onClose,
                  child: Container(
                    width: SizeConfig.r(26),
                    height: SizeConfig.r(26),
                    decoration: BoxDecoration(
                      color: isLight
                          ? const Color(0xFFE2E8F0).withValues(alpha: 0.85)
                          : Colors.white.withValues(alpha: 0.10),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      LucideIcons.x,
                      size: SizeConfig.r(14),
                      color: isLight
                          ? const Color(0xFF334155)
                          : Colors.white.withValues(alpha: 0.85),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Shared frosted glass surface card for Catch the Drop overlays.
class GameFrostedCard extends StatelessWidget {
  const GameFrostedCard({
    super.key,
    required this.child,
    this.padding,
  });

  final Widget child;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final isLight = palette.isLight;
    final isAmoled = palette.background == DailyDropColors.amoledBg;

    return ClipRRect(
      borderRadius: BorderRadius.circular(SizeConfig.r(24)),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
        child: Container(
          width: double.infinity,
          padding: padding ?? EdgeInsets.all(SizeConfig.r(16)),
          decoration: BoxDecoration(
            color: isLight
                ? Colors.white.withValues(alpha: 0.86)
                : isAmoled
                    ? DailyDropColors.amoledSurface.withValues(alpha: 0.90)
                    : const Color(0xFF0E1E3A).withValues(alpha: 0.72),
            borderRadius: BorderRadius.circular(SizeConfig.r(24)),
            border: Border.all(
              color: isLight
                  ? const Color(0xFFCBD5E1).withValues(alpha: 0.85)
                  : Colors.white.withValues(alpha: 0.15),
            ),
          ),
          child: child,
        ),
      ),
    );
  }
}

class GamePillTab extends StatelessWidget {
  const GamePillTab({
    super.key,
    required this.label,
    required this.active,
    required this.onTap,
  });

  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isLight = context.palette.isLight;
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: EdgeInsets.symmetric(
          horizontal: SizeConfig.w(14),
          vertical: SizeConfig.h(6),
        ),
        decoration: BoxDecoration(
          color: active
              ? (isLight
                  ? const Color(0xFF0284C7)
                  : const Color(0xFF0EA5E9).withValues(alpha: 0.30))
              : (isLight
                  ? Colors.white.withValues(alpha: 0.78)
                  : Colors.white.withValues(alpha: 0.06)),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: active
                ? (isLight
                    ? const Color(0xFF0284C7)
                    : const Color(0xFF38BDF8).withValues(alpha: 0.65))
                : (isLight
                    ? const Color(0xFFCBD5E1)
                    : Colors.white.withValues(alpha: 0.12)),
          ),
        ),
        child: Text(
          label,
          style: GoogleFonts.plusJakartaSans(
            fontSize: SizeConfig.sp(11.5),
            fontWeight: FontWeight.w700,
            color: active
                ? Colors.white
                : (isLight
                    ? const Color(0xFF334155)
                    : Colors.white.withValues(alpha: 0.68)),
          ),
        ),
      ),
    );
  }
}

/// Privacy-safe Global Top 10 Leaderboard list with animated entry and rank movement badges.
class GameLeaderboardList extends StatelessWidget {
  const GameLeaderboardList({
    super.key,
    required this.leaderboard,
    this.myRankDelta,
    this.isNewRank = false,
  });

  final List<LeaderboardEntry> leaderboard;
  final int? myRankDelta;
  final bool isNewRank;

  @override
  Widget build(BuildContext context) {
    final isLight = context.palette.isLight;

    if (leaderboard.isEmpty) {
      return Padding(
        padding: EdgeInsets.symmetric(vertical: SizeConfig.h(20)),
        child: Text(
          'Complete today\'s game to appear on the Top 10 leaderboard!',
          textAlign: TextAlign.center,
          style: GoogleFonts.plusJakartaSans(
            fontSize: SizeConfig.sp(12),
            color: isLight
                ? const Color(0xFF475569)
                : Colors.white.withValues(alpha: 0.72),
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Global Top 10',
              style: GoogleFonts.plusJakartaSans(
                fontSize: SizeConfig.sp(13),
                fontWeight: FontWeight.w800,
                color: isLight ? const Color(0xFF0F172A) : Colors.white,
              ),
            ),
            Text(
              'Net XP · Privacy-safe',
              style: GoogleFonts.plusJakartaSans(
                fontSize: SizeConfig.sp(10),
                color: isLight
                    ? const Color(0xFF0284C7)
                    : const Color(0xFF7DD3FC),
              ),
            ),
          ],
        ),
        SizeConfig.verticalSpacer(1.0),
        ...List.generate(leaderboard.length, (i) {
          final entry = leaderboard[i];
          final entryRank = DropGameEngine.getRank(entry.totalXp).current;
          final badge = switch (i) {
            0 => '🥇',
            1 => '🥈',
            2 => '🥉',
            _ => '#${i + 1}',
          };

          final showDelta = entry.isMe && (myRankDelta != null || isNewRank);
          final deltaVal = myRankDelta ?? 0;

          return Container(
            margin: EdgeInsets.only(bottom: SizeConfig.h(7)),
            padding: EdgeInsets.symmetric(
              horizontal: SizeConfig.w(10),
              vertical: SizeConfig.h(8),
            ),
            decoration: BoxDecoration(
              color: entry.isMe
                  ? const Color(0xFF0EA5E9)
                      .withValues(alpha: isLight ? 0.14 : 0.22)
                  : (isLight
                      ? const Color(0xFFF1F5F9)
                      : Colors.white.withValues(alpha: 0.05)),
              borderRadius: BorderRadius.circular(SizeConfig.r(14)),
              border: Border.all(
                color: entry.isMe
                    ? const Color(0xFF0284C7)
                        .withValues(alpha: isLight ? 0.50 : 0.60)
                    : (isLight
                        ? const Color(0xFFE2E8F0)
                        : Colors.white.withValues(alpha: 0.08)),
              ),
            ),
            child: Row(
              children: [
                SizedBox(
                  width: SizeConfig.w(26),
                  child: Text(
                    badge,
                    textAlign: TextAlign.center,
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: SizeConfig.sp(i < 3 ? 15 : 11.5),
                      fontWeight: FontWeight.w800,
                      color: isLight
                          ? const Color(0xFF0369A1)
                          : const Color(0xFFBAE6FD),
                    ),
                  ),
                ),
                SizedBox(width: SizeConfig.w(5)),
                StormAvatar(
                  rankId: entryRank.id,
                  size: SizeConfig.r(30),
                  animate: entry.isMe,
                  showAura: entry.isMe,
                ),
                SizedBox(width: SizeConfig.w(8)),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: SizeConfig.w(4),
                        runSpacing: SizeConfig.h(2),
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            entry.isMe
                                ? '${entry.displayName} (You)'
                                : entry.displayName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: SizeConfig.sp(12),
                              fontWeight: FontWeight.w700,
                              color: isLight
                                  ? const Color(0xFF0F172A)
                                  : Colors.white,
                            ),
                          ),
                          if (showDelta && deltaVal > 0)
                            Container(
                              padding: EdgeInsets.symmetric(
                                horizontal: SizeConfig.w(5),
                                vertical: SizeConfig.h(1.5),
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFF10B981)
                                    .withValues(alpha: 0.2),
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                '▲ +$deltaVal',
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: SizeConfig.sp(8.8),
                                  fontWeight: FontWeight.w900,
                                  color: const Color(0xFF10B981),
                                ),
                              ),
                            ),
                          if (showDelta && deltaVal < 0)
                            Container(
                              padding: EdgeInsets.symmetric(
                                horizontal: SizeConfig.w(5),
                                vertical: SizeConfig.h(1.5),
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFFF43F5E)
                                    .withValues(alpha: 0.2),
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                '▼ $deltaVal',
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: SizeConfig.sp(8.8),
                                  fontWeight: FontWeight.w900,
                                  color: const Color(0xFFF43F5E),
                                ),
                              ),
                            ),
                          if (showDelta && isNewRank)
                            Container(
                              padding: EdgeInsets.symmetric(
                                horizontal: SizeConfig.w(5),
                                vertical: SizeConfig.h(1.5),
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFFF59E0B)
                                    .withValues(alpha: 0.22),
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                '✨ NEW',
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: SizeConfig.sp(8.8),
                                  fontWeight: FontWeight.w900,
                                  color: isLight
                                      ? const Color(0xFFB45309)
                                      : const Color(0xFFFDE68A),
                                ),
                              ),
                            ),
                        ],
                      ),
                      Text(
                        '${entryRank.name} · 🔥 ${entry.streak}d',
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: SizeConfig.sp(10),
                          color: isLight
                              ? const Color(0xFF475569)
                              : const Color(0xFF93C5FD),
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: EdgeInsets.symmetric(
                    horizontal: SizeConfig.w(9),
                    vertical: SizeConfig.h(4),
                  ),
                  decoration: BoxDecoration(
                    color: isLight
                        ? const Color(0xFFE0F2FE)
                        : Colors.white.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    '${entry.totalXp} XP',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: SizeConfig.sp(11.5),
                      fontWeight: FontWeight.w800,
                      color: isLight
                          ? const Color(0xFF0369A1)
                          : const Color(0xFF67E8F9),
                    ),
                  ),
                ),
              ],
            ),
          )
              .animate(delay: Duration(milliseconds: (i * 45).clamp(0, 360)))
              .fadeIn(duration: 280.ms)
              .slideY(begin: 0.18, end: 0, curve: Curves.easeOutCubic);
        }),
      ],
    );
  }
}
