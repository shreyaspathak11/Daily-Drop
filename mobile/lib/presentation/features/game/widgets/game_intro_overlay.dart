import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons/lucide_icons.dart';

import 'package:daily_drop/core/theme/app_theme.dart';
import 'package:daily_drop/core/utils/size_config.dart';
import 'package:daily_drop/domain/entities/game_entity.dart';
import 'package:daily_drop/presentation/features/game/controller/game_controller.dart';
import 'package:daily_drop/presentation/features/game/widgets/game_arcade_painters.dart';
import 'package:daily_drop/presentation/features/game/widgets/game_hud_bar.dart';
import 'package:daily_drop/presentation/features/game/widgets/storm_avatar.dart';

/// Intro screen floating cleanly above the permanently fixed Flame crystal glass.
class GameIntroOverlay extends StatefulWidget {
  const GameIntroOverlay({
    super.key,
    required this.gameState,
    required this.onPlay,
    required this.onRestart,
    required this.onOpenTutorial,
    this.onPreviewRank,
  });

  final DailyGameState gameState;
  final VoidCallback onPlay;
  final VoidCallback onRestart;
  final VoidCallback onOpenTutorial;
  final ValueChanged<DropRankTier>? onPreviewRank;

  @override
  State<GameIntroOverlay> createState() => _GameIntroOverlayState();
}

class _GameIntroOverlayState extends State<GameIntroOverlay> {
  bool _showLeaderboard = false;

  @override
  Widget build(BuildContext context) {
    final isLight = context.palette.isLight;
    final gameState = widget.gameState;
    final rounds = gameState.rounds;
    final canResume = gameState.canResume;
    final saved = gameState.savedProgress;

    return Padding(
      padding: EdgeInsets.fromLTRB(
        SizeConfig.w(16),
        SizeConfig.h(4),
        SizeConfig.w(16),
        SizeConfig.h(145), // Reserves clean space for the permanently fixed bottom crystal glass
      ),
      child: Column(
        children: [
          Text(
            'Catch the Drop',
            style: AppFonts.display(
              size: SizeConfig.sp(25),
              weight: FontWeight.w800,
              color: isLight ? const Color(0xFF0F172A) : Colors.white,
            ),
          ),
          SizeConfig.verticalSpacer(0.8),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              GamePillTab(
                label: '💧 Play',
                active: !_showLeaderboard,
                onTap: () => setState(() => _showLeaderboard = false),
              ),
              SizedBox(width: SizeConfig.w(8)),
              GamePillTab(
                label: '🏆 Top 10',
                active: _showLeaderboard,
                onTap: () => setState(() => _showLeaderboard = true),
              ),
              SizedBox(width: SizeConfig.w(8)),
              GamePillTab(
                label: '? Guide',
                active: false,
                onTap: widget.onOpenTutorial,
              ),
            ],
          ),
          SizeConfig.verticalSpacer(1.2),
          Expanded(
            child: SingleChildScrollView(
              child: _showLeaderboard
                  ? GameFrostedCard(
                      child: GameLeaderboardList(
                        leaderboard: gameState.leaderboard,
                      ),
                    )
                  : Column(
                      children: [
                        GameFrostedCard(
                          child: Column(
                            children: [
                              StormAvatar(
                                rankId: gameState.rankInfo.current.id,
                                size: SizeConfig.r(82),
                                animate: true,
                                showAura: true,
                              ),
                              SizeConfig.verticalSpacer(0.9),
                              Text(
                                stormIdentitySentence(
                                  rankInfo: gameState.rankInfo,
                                  totalXp: gameState.stats.totalXp,
                                ),
                                textAlign: TextAlign.center,
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: SizeConfig.sp(11.8),
                                  fontWeight: FontWeight.w700,
                                  height: 1.4,
                                  color: isLight
                                      ? const Color(0xFF0369A1)
                                      : const Color(0xFFBAE6FD),
                                ),
                              ),
                              SizeConfig.verticalSpacer(0.8),
                              Text(
                                'Pull real news drops down into the glass.\nSwipe across fake drops to pop & burst them!',
                                textAlign: TextAlign.center,
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: SizeConfig.sp(12.2),
                                  fontWeight: FontWeight.w600,
                                  height: 1.42,
                                  color: isLight
                                      ? const Color(0xFF334155)
                                      : Colors.white.withValues(alpha: 0.92),
                                ),
                              ),
                              SizeConfig.verticalSpacer(1.2),
                              Wrap(
                                spacing: SizeConfig.w(6),
                                runSpacing: SizeConfig.h(6),
                                alignment: WrapAlignment.center,
                                children: const [
                                  _RuleChip('+5 XP daily'),
                                  _RuleChip('+1 XP all-correct'),
                                  _RuleChip('-2 XP missed day'),
                                ],
                              ),
                              SizeConfig.verticalSpacer(1.4),
                              VideoRankTrackBar(
                                rankInfo: gameState.rankInfo,
                                totalXp: gameState.stats.totalXp,
                                onSelectTier: widget.onPreviewRank,
                              ),
                            ],
                          ),
                        ),
                        SizeConfig.verticalSpacer(1.4),
                        SizedBox(
                          width: double.infinity,
                          child: GestureDetector(
                            onTap: widget.onPlay,
                            child: Container(
                              padding: EdgeInsets.symmetric(
                                vertical: SizeConfig.h(14),
                              ),
                              decoration: BoxDecoration(
                                gradient: const LinearGradient(
                                  colors: [
                                    Color(0xFF34D399),
                                    Color(0xFF0EA5E9),
                                  ],
                                ),
                                borderRadius: BorderRadius.circular(999),
                                boxShadow: [
                                  BoxShadow(
                                    color: const Color(0xFF10B981)
                                        .withValues(alpha: 0.36),
                                    blurRadius: 16,
                                    offset: const Offset(0, 6),
                                  ),
                                ],
                              ),
                              alignment: Alignment.center,
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    LucideIcons.play,
                                    size: SizeConfig.r(16),
                                    color: const Color(0xFF04121F),
                                  ),
                                  SizedBox(width: SizeConfig.w(6)),
                                  Text(
                                    canResume && saved != null
                                        ? 'Resume Drop ${saved.roundIdx + 1} / ${rounds.length}'
                                        : 'Play Today\'s ${rounds.length} Drops',
                                    style: GoogleFonts.plusJakartaSans(
                                      fontSize: SizeConfig.sp(14.2),
                                      fontWeight: FontWeight.w800,
                                      color: const Color(0xFF04121F),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        if (canResume) ...[
                          SizeConfig.verticalSpacer(0.6),
                          TextButton(
                            onPressed: widget.onRestart,
                            child: Text(
                              'Restart from Drop 1',
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: SizeConfig.sp(11.5),
                                fontWeight: FontWeight.w600,
                                color: isLight
                                    ? const Color(0xFF475569)
                                    : Colors.white.withValues(alpha: 0.65),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
            ),
          ),
        ],
      ),
    );
  }
}

class _RuleChip extends StatelessWidget {
  const _RuleChip(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final isLight = context.palette.isLight;
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: SizeConfig.w(9),
        vertical: SizeConfig.h(4),
      ),
      decoration: BoxDecoration(
        color: isLight
            ? const Color(0xFFE0F2FE)
            : Colors.white.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: isLight
              ? const Color(0xFFBAE6FD)
              : Colors.white.withValues(alpha: 0.12),
        ),
      ),
      child: Text(
        text,
        style: GoogleFonts.plusJakartaSans(
          fontSize: SizeConfig.sp(10),
          fontWeight: FontWeight.w600,
          color: isLight ? const Color(0xFF0369A1) : const Color(0xFFBAE6FD),
        ),
      ),
    );
  }
}
