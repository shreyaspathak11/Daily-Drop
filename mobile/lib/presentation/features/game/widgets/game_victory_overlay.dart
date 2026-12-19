import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:daily_drop/core/theme/app_theme.dart';
import 'package:daily_drop/core/utils/size_config.dart';
import 'package:daily_drop/domain/entities/game_entity.dart';
import 'package:daily_drop/presentation/features/game/controller/game_controller.dart';
import 'package:daily_drop/presentation/features/game/widgets/daily_quests_card.dart';
import 'package:daily_drop/presentation/features/game/widgets/game_arcade_painters.dart';
import 'package:daily_drop/presentation/features/game/widgets/game_hud_bar.dart';
import 'package:daily_drop/presentation/features/game/widgets/storm_avatar.dart';
import 'package:daily_drop/presentation/features/game/widgets/story_wheel.dart';

class StormRushOutcome {
  const StormRushOutcome({
    required this.won,
    required this.survived,
    required this.total,
    required this.bonusXp,
  });

  final bool won;
  final int survived;
  final int total;
  final int bonusXp;
}

enum _VictoryTab { score, leaderboard }

({String title, bool isFull}) _glassLineFor(int score, int total) {
  if (total > 0 && score >= total) {
    return (title: 'Glass Full & Overflowing! ✨', isFull: true);
  }
  if (score >= (total * 0.35).ceil().clamp(2, 6)) {
    return (title: 'Half water, half air — never empty 🌤️', isFull: false);
  }
  return (title: 'Every ocean starts with one drop 🌊', isFull: false);
}

/// Clean visual Victory summary floating above the fixed crystal glass.
class GameVictoryOverlay extends StatefulWidget {
  const GameVictoryOverlay({
    super.key,
    required this.gameState,
    required this.results,
    required this.isPracticeReplay,
    required this.onShareScore,
    required this.onReplay,
    required this.onStartStormRush,
    this.readsToday = 0,
    this.rushOutcome,
    this.xpRollFrom,
    this.myRankDelta,
    this.isNewRank = false,
    this.onWheelTick,
    this.onXpTick,
    this.onXpComplete,
    this.onPreviewRank,
    this.onReadDrop,
  });

  final DailyGameState gameState;
  final List<bool> results;
  final bool isPracticeReplay;
  final VoidCallback onShareScore;
  final VoidCallback onReplay;
  final VoidCallback onStartStormRush;
  final int readsToday;
  final StormRushOutcome? rushOutcome;
  final int? xpRollFrom;
  final int? myRankDelta;
  final bool isNewRank;
  final VoidCallback? onWheelTick;
  final void Function(int step, int totalSteps)? onXpTick;
  final VoidCallback? onXpComplete;
  final ValueChanged<DropRankTier>? onPreviewRank;
  final ValueChanged<String>? onReadDrop;

  @override
  State<GameVictoryOverlay> createState() => _GameVictoryOverlayState();
}

class _GameVictoryOverlayState extends State<GameVictoryOverlay> {
  _VictoryTab _tab = _VictoryTab.score;
  int _displayedXp = 0;
  int _baseXp = 0;
  bool _xpAnimating = false;
  Timer? _startDelayTimer;
  Timer? _tickTimer;

  @override
  void initState() {
    super.initState();
    _kickoffXpAnimation();
  }

  @override
  void didUpdateWidget(covariant GameVictoryOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.gameState.stats.totalXp != widget.gameState.stats.totalXp ||
        oldWidget.xpRollFrom != widget.xpRollFrom) {
      _kickoffXpAnimation();
    }
  }

  void _kickoffXpAnimation() {
    _startDelayTimer?.cancel();
    _tickTimer?.cancel();

    final targetXp = widget.gameState.stats.totalXp;
    final score = widget.results.where((ok) => ok).length;
    final total = widget.gameState.rounds.isEmpty
        ? widget.results.length
        : widget.gameState.rounds.length;
    final xpAwarded = DropGameEngine.calculateRunXp(score, total);
    final fromXp = widget.xpRollFrom != null && widget.xpRollFrom! < targetXp
        ? widget.xpRollFrom!
        : (targetXp - xpAwarded).clamp(0, targetXp);

    _baseXp = fromXp;
    _displayedXp = fromXp;

    if (targetXp <= fromXp) {
      _displayedXp = targetXp;
      _xpAnimating = false;
      return;
    }

    final totalGain = targetXp - fromXp;
    final stepSize = totalGain > 18 ? (totalGain / 14).ceil() : 1;
    final totalSteps = (totalGain / stepSize).ceil().clamp(1, 100);
    final stepMs = (920 ~/ totalSteps).clamp(95, 165);

    _xpAnimating = true;
    var step = 0;

    _startDelayTimer = Timer(const Duration(milliseconds: 360), () {
      if (!mounted) return;
      _tickTimer = Timer.periodic(Duration(milliseconds: stepMs), (timer) {
        if (!mounted) {
          timer.cancel();
          return;
        }
        step++;
        final nextVal = (fromXp + step * stepSize).clamp(fromXp, targetXp);
        setState(() => _displayedXp = nextVal);
        widget.onXpTick?.call(step - 1, totalSteps);
        if (nextVal >= targetXp) {
          timer.cancel();
          setState(() => _xpAnimating = false);
          Future<void>.delayed(const Duration(milliseconds: 90), () {
            if (mounted) widget.onXpComplete?.call();
          });
        }
      });
    });
  }

  @override
  void dispose() {
    _startDelayTimer?.cancel();
    _tickTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isLight = context.palette.isLight;
    final gameState = widget.gameState;
    final rounds = gameState.rounds;
    final score = widget.results.where((ok) => ok).length;
    final total = rounds.isEmpty ? widget.results.length : rounds.length;
    final isPerfect = total > 0 && score >= total;
    final xpAwarded = DropGameEngine.calculateRunXp(score, total);
    final glassLine = _glassLineFor(score, total);

    final wheelItems = <StoryWheelItem>[];
    for (var i = 0; i < rounds.length; i++) {
      final round = rounds[i];
      if (!round.isReal) continue;
      final wasMissed = i < widget.results.length ? !widget.results[i] : false;
      wheelItems.add(StoryWheelItem(round: round, wasMissed: wasMissed));
    }

    final totalXp = gameState.stats.totalXp;

    return Padding(
      padding: EdgeInsets.fromLTRB(
        SizeConfig.w(16),
        SizeConfig.h(4),
        SizeConfig.w(16),
        SizeConfig.h(145),
      ),
      child: Column(
        children: [
          Text(
            isPerfect ? 'Victory' : 'Daily Complete',
            style: AppFonts.display(
              size: SizeConfig.sp(23),
              weight: FontWeight.w900,
              color: isLight ? const Color(0xFF0F172A) : Colors.white,
            ),
          ),
          SizeConfig.verticalSpacer(0.7),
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
            ],
          ),
          SizeConfig.verticalSpacer(0.9),
          Expanded(
            child: SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              child: switch (_tab) {
                _VictoryTab.score => Column(
                    children: [
                      GameFrostedCard(
                        padding: EdgeInsets.all(SizeConfig.r(15)),
                        child: Column(
                          children: [
                            StormAvatar(
                              rankId: gameState.rankInfo.current.id,
                              size: SizeConfig.r(76),
                              animate: true,
                              showAura: true,
                            ),
                            SizeConfig.verticalSpacer(0.8),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(
                                  '$score/$total',
                                  style: AppFonts.display(
                                    size: SizeConfig.sp(24),
                                    weight: FontWeight.w900,
                                    color: isLight
                                        ? const Color(0xFF0F172A)
                                        : Colors.white,
                                  ),
                                ),
                                SizedBox(width: SizeConfig.w(8)),
                                Container(
                                  padding: EdgeInsets.symmetric(
                                    horizontal: SizeConfig.w(10),
                                    vertical: SizeConfig.h(3.5),
                                  ),
                                  decoration: BoxDecoration(
                                    gradient: const LinearGradient(
                                      colors: [
                                        Color(0xFF34D399),
                                        Color(0xFF22D3EE),
                                      ],
                                    ),
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: Text(
                                    '+$xpAwarded XP',
                                    style: GoogleFonts.plusJakartaSans(
                                      fontSize: SizeConfig.sp(10.8),
                                      fontWeight: FontWeight.w900,
                                      color: const Color(0xFF04121F),
                                    ),
                                  ),
                                )
                                    .animate()
                                    .fadeIn(duration: 300.ms)
                                    .scale(
                                      begin: const Offset(0.82, 0.82),
                                      end: const Offset(1, 1),
                                      curve: Curves.elasticOut,
                                    ),
                              ],
                            ),
                            SizeConfig.verticalSpacer(0.4),
                            Text(
                              glassLine.title,
                              textAlign: TextAlign.center,
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: SizeConfig.sp(12.2),
                                fontWeight: FontWeight.w800,
                                color: glassLine.isFull
                                    ? (isLight
                                        ? const Color(0xFFD97706)
                                        : const Color(0xFFFDE68A))
                                    : (isLight
                                        ? const Color(0xFF0369A1)
                                        : const Color(0xFF67E8F9)),
                              ),
                            ),
                            SizeConfig.verticalSpacer(1.0),
                            VideoRankTrackBar(
                              rankInfo: gameState.rankInfo,
                              totalXp: totalXp,
                              baseXp: _baseXp,
                              animatedXp: _displayedXp,
                              xpAnimating: _xpAnimating,
                              onSelectTier: widget.onPreviewRank,
                            ),
                            SizeConfig.verticalSpacer(1.1),
                            Row(
                              children: [
                                Expanded(
                                  child: GestureDetector(
                                    onTap: widget.onShareScore,
                                    child: Container(
                                      padding: EdgeInsets.symmetric(
                                        vertical: SizeConfig.h(10),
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
                                        'Share',
                                        style: GoogleFonts.plusJakartaSans(
                                          fontSize: SizeConfig.sp(12.8),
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
                                      vertical: SizeConfig.h(10),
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
                                        fontSize: SizeConfig.sp(12.2),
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
                      if (widget.rushOutcome != null) ...[
                        SizeConfig.verticalSpacer(0.9),
                        Container(
                          width: double.infinity,
                          padding: EdgeInsets.symmetric(
                            horizontal: SizeConfig.w(14),
                            vertical: SizeConfig.h(9),
                          ),
                          decoration: BoxDecoration(
                            color: (widget.rushOutcome!.bonusXp > 0 ||
                                    widget.rushOutcome!.won)
                                ? (isLight
                                    ? const Color(0xFFECFDF5)
                                    : const Color(0xFF10B981)
                                        .withValues(alpha: 0.16))
                                : (isLight
                                    ? const Color(0xFFFFFBEB)
                                    : const Color(0xFFF59E0B)
                                        .withValues(alpha: 0.16)),
                            borderRadius:
                                BorderRadius.circular(SizeConfig.r(18)),
                            border: Border.all(
                              color: (widget.rushOutcome!.bonusXp > 0 ||
                                      widget.rushOutcome!.won)
                                  ? const Color(0xFF34D399)
                                      .withValues(alpha: 0.45)
                                  : const Color(0xFFFBBF24)
                                      .withValues(alpha: 0.45),
                            ),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                '⚡ ${widget.rushOutcome!.survived}/${widget.rushOutcome!.total}${widget.rushOutcome!.bonusXp > 0 ? ' · +${widget.rushOutcome!.bonusXp} XP' : ''}',
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: SizeConfig.sp(12),
                                  fontWeight: FontWeight.w900,
                                  color: (widget.rushOutcome!.bonusXp > 0 ||
                                          widget.rushOutcome!.won)
                                      ? (isLight
                                          ? const Color(0xFF047857)
                                          : const Color(0xFF6EE7B7))
                                      : (isLight
                                          ? const Color(0xFFB45309)
                                          : const Color(0xFFFDE68A)),
                                ),
                              ),
                              if (widget.rushOutcome!.survived <
                                  widget.rushOutcome!.total)
                                GestureDetector(
                                  onTap: widget.onStartStormRush,
                                  child: Container(
                                    padding: EdgeInsets.symmetric(
                                      horizontal: SizeConfig.w(12),
                                      vertical: SizeConfig.h(4.5),
                                    ),
                                    decoration: BoxDecoration(
                                      gradient: const LinearGradient(
                                        colors: [
                                          Color(0xFFFBBF24),
                                          Color(0xFFFB923C),
                                        ],
                                      ),
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                    child: Text(
                                      'Retry',
                                      style: GoogleFonts.plusJakartaSans(
                                        fontSize: SizeConfig.sp(10.5),
                                        fontWeight: FontWeight.w900,
                                        color: const Color(0xFF04121F),
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ],
                      SizeConfig.verticalSpacer(1.0),
                      GameFrostedCard(
                        padding: EdgeInsets.all(SizeConfig.r(13)),
                        child: DailyQuestsCard(
                          completedQuests: gameState.stats.completedQuests,
                          readsToday: widget.readsToday,
                          canPlayRush: gameState.rushRounds.isNotEmpty ||
                              gameState.rounds.isNotEmpty,
                          onStartStormRush: widget.onStartStormRush,
                          onShareScore: widget.onShareScore,
                        ),
                      ),
                      if (wheelItems.isNotEmpty) ...[
                        SizeConfig.verticalSpacer(1.0),
                        GameFrostedCard(
                          padding: EdgeInsets.symmetric(
                            horizontal: SizeConfig.w(8),
                            vertical: SizeConfig.h(12),
                          ),
                          child: StoryWheel(
                            items: wheelItems,
                            onTick: widget.onWheelTick,
                            onReadDrop: widget.onReadDrop,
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
              },
            ),
          ),
        ],
      ),
    );
  }
}
