import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:daily_drop/core/theme/app_theme.dart';
import 'package:daily_drop/core/utils/size_config.dart';
import 'package:daily_drop/domain/entities/game_entity.dart';
import 'package:daily_drop/presentation/features/game/controller/game_controller.dart';
import 'package:daily_drop/presentation/features/game/widgets/game_arcade_painters.dart';
import 'package:daily_drop/presentation/features/game/widgets/game_hud_bar.dart';

enum _VictoryTab { score, leaderboard, realNews }

/// Victory frosted card floating above the permanently fixed turquoise crystal glass.
/// Highlights today's Real Stories with direct Read links to encourage reading!
class GameVictoryOverlay extends StatefulWidget {
  const GameVictoryOverlay({
    super.key,
    required this.gameState,
    required this.results,
    required this.isPracticeReplay,
    required this.onShareScore,
    required this.onReplay,
    this.onReadDrop,
  });

  final DailyGameState gameState;
  final List<bool> results;
  final bool isPracticeReplay;
  final VoidCallback onShareScore;
  final VoidCallback onReplay;
  final ValueChanged<String>? onReadDrop;

  @override
  State<GameVictoryOverlay> createState() => _GameVictoryOverlayState();
}

class _GameVictoryOverlayState extends State<GameVictoryOverlay> {
  _VictoryTab _tab = _VictoryTab.score;

  @override
  Widget build(BuildContext context) {
    final isLight = context.palette.isLight;
    final gameState = widget.gameState;
    final rounds = gameState.rounds;
    final score = widget.results.where((ok) => ok).length;
    final total = rounds.isEmpty ? widget.results.length : rounds.length;
    final isPerfect = total > 0 && score >= total;
    final xpAwarded = DropGameEngine.calculateRunXp(score, total);
    final realRounds = rounds.where((r) => r.isReal).toList();

    return Padding(
      padding: EdgeInsets.fromLTRB(
        SizeConfig.w(16),
        SizeConfig.h(4),
        SizeConfig.w(16),
        SizeConfig.h(145), // Reserves exact space for the fixed crystal glass below
      ),
      child: Column(
        children: [
          Text(
            isPerfect ? 'Victory' : 'Daily Complete',
            style: AppFonts.display(
              size: SizeConfig.sp(26),
              weight: FontWeight.w900,
              color: isLight ? const Color(0xFF0F172A) : Colors.white,
            ),
          ),
          SizeConfig.verticalSpacer(0.8),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              GamePillTab(
                label: 'Score',
                active: _tab == _VictoryTab.score,
                onTap: () => setState(() => _tab = _VictoryTab.score),
              ),
              SizedBox(width: SizeConfig.w(6)),
              GamePillTab(
                label: '🏆 Top 10',
                active: _tab == _VictoryTab.leaderboard,
                onTap: () => setState(() => _tab = _VictoryTab.leaderboard),
              ),
              SizedBox(width: SizeConfig.w(6)),
              GamePillTab(
                label: 'Real News',
                active: _tab == _VictoryTab.realNews,
                onTap: () => setState(() => _tab = _VictoryTab.realNews),
              ),
            ],
          ),
          SizeConfig.verticalSpacer(1.0),
          Expanded(
            child: SingleChildScrollView(
              child: GameFrostedCard(
                child: switch (_tab) {
                  _VictoryTab.score => Column(
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: widget.results.map((ok) {
                            return Padding(
                              padding: EdgeInsets.symmetric(
                                horizontal: SizeConfig.w(3.5),
                              ),
                              child: GlossyTeardropIcon(
                                size: SizeConfig.r(19),
                                state: ok
                                    ? TeardropVisualState.correct
                                    : TeardropVisualState.wrong,
                              ),
                            );
                          }).toList(),
                        ),
                        SizeConfig.verticalSpacer(0.8),
                        Text(
                          '$score/$total',
                          style: AppFonts.display(
                            size: SizeConfig.sp(28),
                            weight: FontWeight.w900,
                            color: isLight
                                ? const Color(0xFF0F172A)
                                : Colors.white,
                          ),
                        ),
                        SizeConfig.verticalSpacer(0.4),
                        Container(
                          padding: EdgeInsets.symmetric(
                            horizontal: SizeConfig.w(12),
                            vertical: SizeConfig.h(4),
                          ),
                          decoration: BoxDecoration(
                            color: isLight
                                ? const Color(0xFFE0F2FE)
                                : const Color(0xFF0EA5E9)
                                    .withValues(alpha: 0.22),
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(
                              color: isLight
                                  ? const Color(0xFF7DD3FC)
                                  : const Color(0xFF38BDF8)
                                      .withValues(alpha: 0.45),
                            ),
                          ),
                          child: Text(
                            widget.isPracticeReplay
                                ? 'Practice Replay · Daily XP already claimed'
                                : isPerfect
                                    ? '+$xpAwarded XP (+5 daily · +1 perfect)'
                                    : '+$xpAwarded XP (daily complete)',
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: SizeConfig.sp(11),
                              fontWeight: FontWeight.w700,
                              color: isLight
                                  ? const Color(0xFF0369A1)
                                  : const Color(0xFF7DD3FC),
                            ),
                          ),
                        ),
                        SizeConfig.verticalSpacer(1.2),
                        StormIdentityPill(rankInfo: gameState.rankInfo),
                        SizeConfig.verticalSpacer(1.0),
                        VideoRankTrackBar(
                          rankInfo: gameState.rankInfo,
                          totalXp: gameState.stats.totalXp,
                        ),
                        SizeConfig.verticalSpacer(0.7),
                        Text(
                          StormIdentityPill.journeyTagline(
                            gameState.rankInfo.current.id,
                          ),
                          textAlign: TextAlign.center,
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: SizeConfig.sp(10.6),
                            fontWeight: FontWeight.w600,
                            color: isLight
                                ? const Color(0xFF0369A1)
                                : const Color(0xFFBAE6FD),
                          ),
                        ),
                        if (gameState.stats.missedDaysPenalty > 0) ...[
                          SizeConfig.verticalSpacer(0.6),
                          Text(
                            'Includes -${gameState.stats.missedDaysPenalty} XP from missed days (-2 XP/day)',
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: SizeConfig.sp(9.8),
                              color: isLight
                                  ? const Color(0xFFE11D48)
                                  : const Color(0xFFFDA4AF),
                            ),
                          ),
                        ],
                        SizeConfig.verticalSpacer(1.4),
                        Row(
                          children: [
                            Expanded(
                              child: GestureDetector(
                                onTap: widget.onShareScore,
                                child: Container(
                                  padding: EdgeInsets.symmetric(
                                    vertical: SizeConfig.h(11),
                                  ),
                                  decoration: BoxDecoration(
                                    color: isLight
                                        ? const Color(0xFF0284C7)
                                        : Colors.white.withValues(alpha: 0.14),
                                    borderRadius: BorderRadius.circular(999),
                                    border: Border.all(
                                      color: isLight
                                          ? const Color(0xFF0284C7)
                                          : Colors.white
                                              .withValues(alpha: 0.28),
                                    ),
                                  ),
                                  alignment: Alignment.center,
                                  child: Text(
                                    'Share Score',
                                    style: GoogleFonts.plusJakartaSans(
                                      fontSize: SizeConfig.sp(13),
                                      fontWeight: FontWeight.w800,
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            SizedBox(width: SizeConfig.w(10)),
                            GestureDetector(
                              onTap: widget.onReplay,
                              child: Container(
                                padding: EdgeInsets.symmetric(
                                  horizontal: SizeConfig.w(16),
                                  vertical: SizeConfig.h(11),
                                ),
                                decoration: BoxDecoration(
                                  color: isLight
                                      ? const Color(0xFFF1F5F9)
                                      : Colors.white.withValues(alpha: 0.06),
                                  borderRadius: BorderRadius.circular(999),
                                  border: Border.all(
                                    color: isLight
                                        ? const Color(0xFFCBD5E1)
                                        : Colors.white.withValues(alpha: 0.14),
                                  ),
                                ),
                                child: Text(
                                  'Replay',
                                  style: GoogleFonts.plusJakartaSans(
                                    fontSize: SizeConfig.sp(12.5),
                                    fontWeight: FontWeight.w700,
                                    color: isLight
                                        ? const Color(0xFF334155)
                                        : const Color(0xFFBAE6FD),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                        if (realRounds.isNotEmpty) ...[
                          SizeConfig.verticalSpacer(1.0),
                          GestureDetector(
                            onTap: () =>
                                setState(() => _tab = _VictoryTab.realNews),
                            child: Container(
                              width: double.infinity,
                              padding: EdgeInsets.symmetric(
                                vertical: SizeConfig.h(10),
                              ),
                              decoration: BoxDecoration(
                                color: isLight
                                    ? const Color(0xFFE0F2FE)
                                    : const Color(0xFF0EA5E9)
                                        .withValues(alpha: 0.18),
                                borderRadius:
                                    BorderRadius.circular(SizeConfig.r(14)),
                                border: Border.all(
                                  color: isLight
                                      ? const Color(0xFF7DD3FC)
                                      : const Color(0xFF38BDF8)
                                          .withValues(alpha: 0.45),
                                ),
                              ),
                              alignment: Alignment.center,
                              child: Text(
                                '📰 Read Today\'s ${realRounds.length} Real Stories →',
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: SizeConfig.sp(12),
                                  fontWeight: FontWeight.w800,
                                  color: isLight
                                      ? const Color(0xFF0369A1)
                                      : const Color(0xFFBAE6FD),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  _VictoryTab.leaderboard => GameLeaderboardList(
                      leaderboard: gameState.leaderboard,
                    ),
                  _VictoryTab.realNews => Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '📰 Today\'s Real News — Tap to Read',
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: SizeConfig.sp(12),
                            fontWeight: FontWeight.w800,
                            color: isLight
                                ? const Color(0xFF0369A1)
                                : const Color(0xFFBAE6FD),
                          ),
                        ),
                        SizeConfig.verticalSpacer(1.0),
                        ...realRounds.map(
                          (round) => Container(
                            margin: EdgeInsets.only(bottom: SizeConfig.h(8)),
                            padding: EdgeInsets.all(SizeConfig.r(11)),
                            decoration: BoxDecoration(
                              color: isLight
                                  ? const Color(0xFFF8FAFC)
                                  : Colors.white.withValues(alpha: 0.06),
                              borderRadius:
                                  BorderRadius.circular(SizeConfig.r(16)),
                              border: Border.all(
                                color: isLight
                                    ? const Color(0xFFCBD5E1)
                                    : const Color(0xFF38BDF8)
                                        .withValues(alpha: 0.25),
                              ),
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Container(
                                        padding: EdgeInsets.symmetric(
                                          horizontal: SizeConfig.w(7),
                                          vertical: SizeConfig.h(2),
                                        ),
                                        decoration: BoxDecoration(
                                          color: const Color(0xFF10B981)
                                              .withValues(
                                                  alpha: isLight ? 0.14 : 0.2),
                                          borderRadius:
                                              BorderRadius.circular(999),
                                        ),
                                        child: Text(
                                          'REAL · ${round.sourceTag}',
                                          style: GoogleFonts.plusJakartaSans(
                                            fontSize: SizeConfig.sp(9.2),
                                            fontWeight: FontWeight.w800,
                                            color: isLight
                                                ? const Color(0xFF047857)
                                                : const Color(0xFF6EE7B7),
                                          ),
                                        ),
                                      ),
                                      SizeConfig.verticalSpacer(0.5),
                                      Text(
                                        round.claim,
                                        style: GoogleFonts.plusJakartaSans(
                                          fontSize: SizeConfig.sp(12),
                                          fontWeight: FontWeight.w700,
                                          height: 1.35,
                                          color: isLight
                                              ? const Color(0xFF0F172A)
                                              : Colors.white,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                SizedBox(width: SizeConfig.w(10)),
                                GestureDetector(
                                  onTap: () {
                                    Navigator.of(context).pop();
                                    if (round.dropId != null &&
                                        widget.onReadDrop != null) {
                                      widget.onReadDrop!(round.dropId!);
                                    }
                                  },
                                  child: Container(
                                    padding: EdgeInsets.symmetric(
                                      horizontal: SizeConfig.w(11),
                                      vertical: SizeConfig.h(7),
                                    ),
                                    decoration: BoxDecoration(
                                      gradient: const LinearGradient(
                                        colors: [
                                          Color(0xFF38BDF8),
                                          Color(0xFF22D3EE),
                                        ],
                                      ),
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                    child: Text(
                                      'Read →',
                                      style: GoogleFonts.plusJakartaSans(
                                        fontSize: SizeConfig.sp(11),
                                        fontWeight: FontWeight.w800,
                                        color: const Color(0xFF041426),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}
