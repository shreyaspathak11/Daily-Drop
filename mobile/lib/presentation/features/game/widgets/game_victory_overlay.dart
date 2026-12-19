import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons/lucide_icons.dart';

import 'package:daily_drop/core/theme/app_theme.dart';
import 'package:daily_drop/core/utils/size_config.dart';
import 'package:daily_drop/domain/entities/game_entity.dart';
import 'package:daily_drop/presentation/features/game/controller/game_controller.dart';
import 'package:daily_drop/presentation/features/game/widgets/game_arcade_painters.dart';
import 'package:daily_drop/presentation/features/game/widgets/game_hud_bar.dart';
import 'package:daily_drop/presentation/features/game/widgets/storm_avatar.dart';
import 'package:daily_drop/presentation/features/game/widgets/story_wheel.dart';

enum _VictoryTab { score, leaderboard, realNews }

class _GlassMessage {
  const _GlassMessage({
    required this.title,
    required this.body,
    required this.isFull,
  });

  final String title;
  final String body;
  final bool isFull;
}

_GlassMessage _glassMessageFor(int score, int total) {
  if (total > 0 && score >= total) {
    return const _GlassMessage(
      title: 'Glass Full & Overflowing! ✨',
      body:
          'You gathered all the important headlines today — nothing slipped past you!',
      isFull: true,
    );
  }
  if (score >= (total * 0.35).ceil().clamp(2, 6)) {
    return const _GlassMessage(
      title: 'Half Water, Half Air — Never Empty 🌤️',
      body:
          'No worries! Your glass is filled with half water and half air, not empty. See you tomorrow — stay updated and spin through the drops you missed!',
      isFull: false,
    );
  }
  return const _GlassMessage(
    title: 'Every Ocean Starts With One Drop 🌊',
    body:
        'No worries — spin the Story Wheel below to catch up on today\'s real headlines. Tomorrow is your comeback!',
    isFull: false,
  );
}

/// Victory frosted card floating above the permanently fixed turquoise crystal glass.
/// Features animated StormAvatar, XP roll-up, poetic glass copy, and 3D Story Wheel!
class GameVictoryOverlay extends StatefulWidget {
  const GameVictoryOverlay({
    super.key,
    required this.gameState,
    required this.results,
    required this.isPracticeReplay,
    required this.onShareScore,
    required this.onReplay,
    this.xpRollFrom,
    this.myRankDelta,
    this.isNewRank = false,
    this.onWheelTick,
    this.onReadDrop,
  });

  final DailyGameState gameState;
  final List<bool> results;
  final bool isPracticeReplay;
  final VoidCallback onShareScore;
  final VoidCallback onReplay;
  final int? xpRollFrom;
  final int? myRankDelta;
  final bool isNewRank;
  final VoidCallback? onWheelTick;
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
    final missedCount = (widget.results.length - score).clamp(0, total);
    final isPerfect = total > 0 && score >= total;
    final xpAwarded = DropGameEngine.calculateRunXp(score, total);
    final glassCopy = _glassMessageFor(score, total);

    final wheelItems = <StoryWheelItem>[];
    for (var i = 0; i < rounds.length; i++) {
      final round = rounds[i];
      if (!round.isReal) continue;
      final wasMissed = i < widget.results.length ? !widget.results[i] : false;
      wheelItems.add(StoryWheelItem(round: round, wasMissed: wasMissed));
    }

    final totalXp = gameState.stats.totalXp;
    final rollBegin = widget.xpRollFrom ?? totalXp;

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
              size: SizeConfig.sp(25),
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
                label: 'Story Wheel',
                active: _tab == _VictoryTab.realNews,
                onTap: () => setState(() => _tab = _VictoryTab.realNews),
              ),
            ],
          ),
          SizeConfig.verticalSpacer(1.0),
          Expanded(
            child: SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              child: switch (_tab) {
                _VictoryTab.score => Column(
                    children: [
                      GameFrostedCard(
                        child: Column(
                          children: [
                            StormAvatar(
                              rankId: gameState.rankInfo.current.id,
                              size: SizeConfig.r(80),
                              animate: true,
                              showAura: true,
                            ),
                            SizeConfig.verticalSpacer(0.8),
                            Container(
                              padding: EdgeInsets.symmetric(
                                horizontal: SizeConfig.w(12),
                                vertical: SizeConfig.h(4),
                              ),
                              decoration: BoxDecoration(
                                gradient: widget.isPracticeReplay
                                    ? null
                                    : const LinearGradient(
                                        colors: [
                                          Color(0xFF34D399),
                                          Color(0xFF22D3EE),
                                        ],
                                      ),
                                color: widget.isPracticeReplay
                                    ? (isLight
                                        ? const Color(0xFFE0F2FE)
                                        : Colors.white.withValues(alpha: 0.12))
                                    : null,
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    LucideIcons.sparkles,
                                    size: SizeConfig.r(12),
                                    color: widget.isPracticeReplay
                                        ? (isLight
                                            ? const Color(0xFF0369A1)
                                            : const Color(0xFFBAE6FD))
                                        : const Color(0xFF04121F),
                                  ),
                                  SizedBox(width: SizeConfig.w(4)),
                                  Text(
                                    widget.isPracticeReplay
                                        ? 'Practice Replay · Daily XP claimed'
                                        : isPerfect
                                            ? '+$xpAwarded XP · Perfect Bonus!'
                                            : '+$xpAwarded XP · Daily Complete',
                                    style: GoogleFonts.plusJakartaSans(
                                      fontSize: SizeConfig.sp(10.8),
                                      fontWeight: FontWeight.w900,
                                      color: widget.isPracticeReplay
                                          ? (isLight
                                              ? const Color(0xFF0369A1)
                                              : const Color(0xFFBAE6FD))
                                          : const Color(0xFF04121F),
                                    ),
                                  ),
                                ],
                              ),
                            )
                                .animate()
                                .fadeIn(duration: 320.ms)
                                .scale(
                                  begin: const Offset(0.82, 0.82),
                                  end: const Offset(1, 1),
                                  curve: Curves.elasticOut,
                                ),
                            SizeConfig.verticalSpacer(0.9),
                            Text(
                              glassCopy.title,
                              textAlign: TextAlign.center,
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: SizeConfig.sp(13.5),
                                fontWeight: FontWeight.w900,
                                color: glassCopy.isFull
                                    ? (isLight
                                        ? const Color(0xFFD97706)
                                        : const Color(0xFFFDE68A))
                                    : (isLight
                                        ? const Color(0xFF0369A1)
                                        : const Color(0xFF67E8F9)),
                              ),
                            ),
                            SizeConfig.verticalSpacer(0.4),
                            Text(
                              glassCopy.body,
                              textAlign: TextAlign.center,
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: SizeConfig.sp(11.3),
                                height: 1.4,
                                color: isLight
                                    ? const Color(0xFF475569)
                                    : Colors.white.withValues(alpha: 0.82),
                              ),
                            ),
                            SizeConfig.verticalSpacer(1.0),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: widget.results.map((ok) {
                                return Padding(
                                  padding: EdgeInsets.symmetric(
                                    horizontal: SizeConfig.w(3.5),
                                  ),
                                  child: GlossyTeardropIcon(
                                    size: SizeConfig.r(18),
                                    state: ok
                                        ? TeardropVisualState.correct
                                        : TeardropVisualState.wrong,
                                  ),
                                );
                              }).toList(),
                            ),
                            SizeConfig.verticalSpacer(0.7),
                            TweenAnimationBuilder<int>(
                              tween: IntTween(begin: rollBegin, end: totalXp),
                              duration: const Duration(milliseconds: 850),
                              curve: Curves.easeOutCubic,
                              builder: (context, animatedXp, _) {
                                return Text(
                                  '$score/$total Drops · $animatedXp XP',
                                  style: AppFonts.display(
                                    size: SizeConfig.sp(21),
                                    weight: FontWeight.w900,
                                    color: isLight
                                        ? const Color(0xFF0F172A)
                                        : Colors.white,
                                  ),
                                );
                              },
                            ),
                            SizeConfig.verticalSpacer(1.1),
                            VideoRankTrackBar(
                              rankInfo: gameState.rankInfo,
                              totalXp: totalXp,
                            ),
                            SizeConfig.verticalSpacer(0.7),
                            Text(
                              stormIdentitySentence(
                                rankInfo: gameState.rankInfo,
                                totalXp: totalXp,
                              ),
                              textAlign: TextAlign.center,
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: SizeConfig.sp(11),
                                fontWeight: FontWeight.w700,
                                height: 1.38,
                                color: isLight
                                    ? const Color(0xFF334155)
                                    : const Color(0xFFBAE6FD),
                              ),
                            ),
                            if (gameState.stats.missedDaysPenalty > 0) ...[
                              SizeConfig.verticalSpacer(0.5),
                              Text(
                                'Includes -${gameState.stats.missedDaysPenalty} XP from missed days (-2 XP/day)',
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: SizeConfig.sp(9.6),
                                  color: isLight
                                      ? const Color(0xFFE11D48)
                                      : const Color(0xFFFDA4AF),
                                ),
                              ),
                            ],
                            SizeConfig.verticalSpacer(1.3),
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
                                            : Colors.white
                                                .withValues(alpha: 0.14),
                                        borderRadius:
                                            BorderRadius.circular(999),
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
                                          : Colors.white
                                              .withValues(alpha: 0.06),
                                      borderRadius: BorderRadius.circular(999),
                                      border: Border.all(
                                        color: isLight
                                            ? const Color(0xFFCBD5E1)
                                            : Colors.white
                                                .withValues(alpha: 0.14),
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
                          ],
                        ),
                      ),
                      if (wheelItems.isNotEmpty) ...[
                        SizeConfig.verticalSpacer(1.2),
                        GameFrostedCard(
                          padding: EdgeInsets.symmetric(
                            horizontal: SizeConfig.w(10),
                            vertical: SizeConfig.h(14),
                          ),
                          child: Column(
                            children: [
                              if (missedCount > 0) ...[
                                Padding(
                                  padding: EdgeInsets.symmetric(
                                    horizontal: SizeConfig.w(8),
                                  ),
                                  child: Text(
                                    'Oh, you missed $missedCount ${missedCount == 1 ? 'drop' : 'drops'} — spin the wheel to read the real stories!',
                                    textAlign: TextAlign.center,
                                    style: GoogleFonts.plusJakartaSans(
                                      fontSize: SizeConfig.sp(11.6),
                                      fontWeight: FontWeight.w800,
                                      color: isLight
                                          ? const Color(0xFFB45309)
                                          : const Color(0xFFFDE68A),
                                    ),
                                  ),
                                ),
                                SizeConfig.verticalSpacer(0.8),
                              ],
                              StoryWheel(
                                items: wheelItems,
                                onTick: widget.onWheelTick,
                                onReadDrop: widget.onReadDrop,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                _VictoryTab.leaderboard => GameFrostedCard(
                    child: GameLeaderboardList(
                      leaderboard: gameState.leaderboard,
                      myRankDelta: widget.myRankDelta,
                      isNewRank: widget.isNewRank,
                    ),
                  ),
                _VictoryTab.realNews => GameFrostedCard(
                    padding: EdgeInsets.symmetric(
                      horizontal: SizeConfig.w(10),
                      vertical: SizeConfig.h(14),
                    ),
                    child: Column(
                      children: [
                        Text(
                          '📰 Today\'s Real Headlines — Spin & Tap Read',
                          textAlign: TextAlign.center,
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: SizeConfig.sp(12),
                            fontWeight: FontWeight.w800,
                            color: isLight
                                ? const Color(0xFF0369A1)
                                : const Color(0xFFBAE6FD),
                          ),
                        ),
                        SizeConfig.verticalSpacer(0.8),
                        StoryWheel(
                          items: wheelItems,
                          onTick: widget.onWheelTick,
                          onReadDrop: widget.onReadDrop,
                        ),
                      ],
                    ),
                  ),
              },
            ),
          ),
        ],
      ),
    );
  }
}
