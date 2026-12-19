import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons/lucide_icons.dart';

import 'package:daily_drop/core/theme/app_theme.dart';
import 'package:daily_drop/core/utils/size_config.dart';
import 'package:daily_drop/presentation/features/game/controller/game_controller.dart';
import 'package:daily_drop/presentation/features/game/widgets/storm_avatar.dart';

/// Profile Storm Rank card displayed inside OptionsScreen with the living animated
/// Pixar Storm Mascot, XP progress toward the next rank, and quick launch CTA.
class OptionsStormRankCard extends ConsumerStatefulWidget {
  const OptionsStormRankCard({
    super.key,
    required this.onPlayGame,
  });

  final VoidCallback onPlayGame;

  @override
  ConsumerState<OptionsStormRankCard> createState() =>
      _OptionsStormRankCardState();
}

class _OptionsStormRankCardState extends ConsumerState<OptionsStormRankCard> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        ref.read(dailyGameProvider.notifier).loadIfNeeded();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final isLight = palette.isLight;
    final gameState = ref.watch(dailyGameProvider);
    final totalXp = gameState.stats.totalXp;
    final streak = gameState.stats.streak;
    final rankInfo = gameState.rankInfo;
    final message = stormIdentitySentence(
      rankInfo: rankInfo,
      totalXp: totalXp,
    );

    return Container(
      padding: EdgeInsets.all(SizeConfig.r(15)),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(SizeConfig.r(20)),
        border: Border.all(color: palette.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              StormAvatar(
                rankId: rankInfo.current.id,
                size: SizeConfig.r(64),
                animate: true,
                showAura: true,
              ),
              SizedBox(width: SizeConfig.w(13)),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: SizeConfig.w(6),
                      runSpacing: SizeConfig.h(4),
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          rankInfo.current.name,
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: SizeConfig.sp(15.5),
                            fontWeight: FontWeight.w800,
                            color: palette.textPrimary,
                          ),
                        ),
                        Container(
                          padding: EdgeInsets.symmetric(
                            horizontal: SizeConfig.w(8),
                            vertical: SizeConfig.h(2.5),
                          ),
                          decoration: BoxDecoration(
                            color: isLight
                                ? const Color(0xFFE0F2FE)
                                : const Color(0xFF0EA5E9)
                                    .withValues(alpha: 0.18),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            '$totalXp XP',
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: SizeConfig.sp(10.5),
                              fontWeight: FontWeight.w800,
                              color: isLight
                                  ? const Color(0xFF0369A1)
                                  : const Color(0xFF67E8F9),
                            ),
                          ),
                        ),
                        if (streak > 0)
                          Container(
                            padding: EdgeInsets.symmetric(
                              horizontal: SizeConfig.w(7),
                              vertical: SizeConfig.h(2.5),
                            ),
                            decoration: BoxDecoration(
                              color: isLight
                                  ? const Color(0xFFFFEDD5)
                                  : const Color(0xFFF59E0B)
                                      .withValues(alpha: 0.18),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              '🔥 ${streak}d',
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: SizeConfig.sp(10.5),
                                fontWeight: FontWeight.w800,
                                color: isLight
                                    ? const Color(0xFFB45309)
                                    : const Color(0xFFFDE68A),
                              ),
                            ),
                          ),
                      ],
                    ),
                    SizeConfig.verticalSpacer(0.5),
                    Text(
                      message,
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: SizeConfig.sp(11.8),
                        height: 1.4,
                        color: palette.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          SizeConfig.verticalSpacer(1.3),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '${rankInfo.current.emoji} ${rankInfo.current.name}',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: SizeConfig.sp(10.5),
                  fontWeight: FontWeight.w700,
                  color: palette.textSecondary,
                ),
              ),
              Text(
                rankInfo.next != null
                    ? '${rankInfo.xpToNext} XP to ${rankInfo.next!.name}'
                    : '🌀 Apex Storm Unlocked',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: SizeConfig.sp(10.5),
                  fontWeight: FontWeight.w700,
                  color: palette.accent,
                ),
              ),
            ],
          ),
          SizeConfig.verticalSpacer(0.6),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              value: rankInfo.progress,
              minHeight: SizeConfig.h(7),
              backgroundColor: isLight
                  ? const Color(0xFFE2E8F0)
                  : Colors.white.withValues(alpha: 0.10),
              valueColor: const AlwaysStoppedAnimation<Color>(
                Color(0xFF38BDF8),
              ),
            ),
          ),
          SizeConfig.verticalSpacer(1.3),
          GestureDetector(
            onTap: widget.onPlayGame,
            child: Container(
              width: double.infinity,
              padding: EdgeInsets.symmetric(vertical: SizeConfig.h(10)),
              decoration: BoxDecoration(
                color: isLight
                    ? const Color(0xFFE0F2FE)
                    : const Color(0xFF0EA5E9).withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(SizeConfig.r(14)),
                border: Border.all(
                  color: isLight
                      ? const Color(0xFFBAE6FD)
                      : const Color(0xFF38BDF8).withValues(alpha: 0.35),
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    LucideIcons.gamepad2,
                    size: SizeConfig.r(16),
                    color: isLight
                        ? const Color(0xFF0369A1)
                        : const Color(0xFF67E8F9),
                  ),
                  SizedBox(width: SizeConfig.w(7)),
                  Text(
                    'Play Catch the Drop to Earn XP',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: SizeConfig.sp(12.2),
                      fontWeight: FontWeight.w800,
                      color: isLight
                          ? const Color(0xFF0369A1)
                          : const Color(0xFFBAE6FD),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

