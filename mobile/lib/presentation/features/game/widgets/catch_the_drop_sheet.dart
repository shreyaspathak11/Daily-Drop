import 'dart:async';
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:share_plus/share_plus.dart';

import 'package:daily_drop/core/animations/motion_curves.dart';
import 'package:daily_drop/core/config/env_config.dart';
import 'package:daily_drop/core/theme/app_theme.dart';
import 'package:daily_drop/core/utils/size_config.dart';
import 'package:daily_drop/data/providers/app_providers.dart';
import 'package:daily_drop/domain/entities/game_entity.dart';
import 'package:daily_drop/presentation/features/game/controller/game_controller.dart';
import 'package:daily_drop/presentation/features/game/widgets/game_arcade_painters.dart';

const String _tutorialSeenKey = 'dd_game_tutorial_seen_v1';
const double _swipeBurstThresholdPx = 54.0;
const double _pullCatchThresholdPx = 46.0;

Future<void> showCatchTheDropSheet(
  BuildContext context, {
  ValueChanged<String>? onJumpToDrop,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _CatchTheDropSheet(onJumpToDrop: onJumpToDrop),
  );
}

enum _GamePhase { intro, playing, feedback, summary }

enum _SummaryTab { score, leaderboard, stories }

class _CatchTheDropSheet extends ConsumerStatefulWidget {
  const _CatchTheDropSheet({this.onJumpToDrop});

  final ValueChanged<String>? onJumpToDrop;

  @override
  ConsumerState<_CatchTheDropSheet> createState() => _CatchTheDropSheetState();
}

class _CatchTheDropSheetState extends ConsumerState<_CatchTheDropSheet>
    with TickerProviderStateMixin {
  late final AnimationController _ambientController;
  late final AnimationController _fallController;
  late final AnimationController _fxController;

  _GamePhase _phase = _GamePhase.intro;
  _SummaryTab _summaryTab = _SummaryTab.score;
  bool _showIntroLeaderboard = false;
  bool _showTutorial = false;
  bool _syncedInitialPhase = false;

  int _roundIdx = 0;
  List<bool> _results = [];
  bool _lastCorrect = false;
  String _lastAction = 'catch';
  GameRound? _lastRound;
  bool _isPracticeReplay = false;
  Offset _dragOffset = Offset.zero;
  Timer? _autoAdvanceTimer;

  @override
  void initState() {
    super.initState();
    _ambientController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 9),
    )..repeat();

    _fallController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 11),
    )..addStatusListener((status) {
        if (status == AnimationStatus.completed &&
            _phase == _GamePhase.playing) {
          _submitAnswer('timeout');
        }
      });

    _fxController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 680),
    );

    final initial = ref.read(dailyGameProvider);
    if (initial.hasLoaded && initial.rounds.isNotEmpty) {
      _syncPhaseFromState(initial);
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref.read(dailyGameProvider.notifier).loadIfNeeded().then((_) {
        if (!mounted) return;
        if (!_syncedInitialPhase) {
          setState(() => _syncPhaseFromState(ref.read(dailyGameProvider)));
        }
      });
    });
  }

  void _syncPhaseFromState(DailyGameState gameState) {
    if (!gameState.hasLoaded || gameState.rounds.isEmpty) return;
    _syncedInitialPhase = true;
    if (gameState.stats.playedToday && gameState.stats.todayResults.isNotEmpty) {
      _results = List<bool>.from(gameState.stats.todayResults);
      _phase = _GamePhase.summary;
      _summaryTab = _SummaryTab.score;
    } else if (gameState.canResume && gameState.savedProgress != null) {
      _roundIdx = gameState.savedProgress!.roundIdx;
      _results = List<bool>.from(gameState.savedProgress!.results);
      _phase = _GamePhase.intro;
    } else {
      _roundIdx = 0;
      _results = [];
      _phase = _GamePhase.intro;
    }
  }

  @override
  void dispose() {
    _autoAdvanceTimer?.cancel();
    _ambientController.dispose();
    _fallController.dispose();
    _fxController.dispose();
    super.dispose();
  }

  void _startOrResumeRun({bool forceFresh = false}) {
    MotionCurves.impactLight();
    _autoAdvanceTimer?.cancel();
    final gameState = ref.read(dailyGameProvider);
    final controller = ref.read(dailyGameProvider.notifier);
    final shouldResume = !forceFresh && gameState.canResume;
    final tutorialSeen =
        ref.read(sharedPrefsProvider).getBool(_tutorialSeenKey) == true;

    if (forceFresh) {
      controller.clearMidGameProgress();
    }

    setState(() {
      _isPracticeReplay = gameState.stats.playedToday;
      _showIntroLeaderboard = false;
      _dragOffset = Offset.zero;
      if (shouldResume && gameState.savedProgress != null) {
        _roundIdx = gameState.savedProgress!.roundIdx;
        _results = List<bool>.from(gameState.savedProgress!.results);
      } else {
        _roundIdx = 0;
        _results = [];
      }
      _lastRound = null;
      _phase = _GamePhase.playing;
      _showTutorial = !tutorialSeen;
    });
    _fxController.reset();
    if (tutorialSeen) {
      _fallController.forward(from: 0);
    } else {
      _fallController.reset();
    }
  }

  void _dismissTutorial() {
    MotionCurves.tapTick();
    ref.read(sharedPrefsProvider).setBool(_tutorialSeenKey, true);
    setState(() => _showTutorial = false);
    if (_phase == _GamePhase.playing) {
      _fallController.forward(from: 0);
    }
  }

  void _submitAnswer(String action) {
    _fallController.stop();
    _autoAdvanceTimer?.cancel();
    final gameState = ref.read(dailyGameProvider);
    if (_roundIdx >= gameState.rounds.length) return;
    final round = gameState.rounds[_roundIdx];
    final correct = action == 'timeout'
        ? false
        : action == 'catch'
            ? round.isReal
            : !round.isReal;

    if (correct) {
      MotionCurves.impactLight();
    } else {
      MotionCurves.tapTick();
    }

    final nextResults = [..._results, correct];

    // Persist same-day mid-game progress via Riverpod GameController
    if (!_isPracticeReplay && _roundIdx + 1 < gameState.rounds.length) {
      ref.read(dailyGameProvider.notifier).recordMidGameProgress(
            nextRoundIdx: _roundIdx + 1,
            results: nextResults,
          );
    }

    setState(() {
      _results = nextResults;
      _lastCorrect = correct;
      _lastAction = action;
      _lastRound = round;
      _dragOffset = Offset.zero;
      _phase = _GamePhase.feedback;
    });
    _fxController.forward(from: 0);

    // Auto-advance cleanly after brief punchy flash — no explanation wall mid-game!
    _autoAdvanceTimer = Timer(const Duration(milliseconds: 900), () {
      if (!mounted) return;
      _advanceRound();
    });
  }

  Future<void> _advanceRound() async {
    final gameState = ref.read(dailyGameProvider);
    final nextIdx = _roundIdx + 1;
    if (nextIdx >= gameState.rounds.length) {
      final score = _results.where((ok) => ok).length;
      final total =
          gameState.rounds.isEmpty ? _results.length : gameState.rounds.length;

      setState(() {
        _summaryTab = _SummaryTab.score;
        _phase = _GamePhase.summary;
      });

      if (!_isPracticeReplay) {
        await ref.read(dailyGameProvider.notifier).completeRun(
              score: score,
              totalRounds: total,
              results: _results,
            );
      }
    } else {
      setState(() {
        _roundIdx = nextIdx;
        _lastRound = null;
        _dragOffset = Offset.zero;
        _phase = _GamePhase.playing;
      });
      _fxController.reset();
      _fallController.forward(from: 0);
    }
  }

  Future<void> _shareScorecard() async {
    MotionCurves.tapTick();
    final gameState = ref.read(dailyGameProvider);
    final score = _results.where((ok) => ok).length;
    final rankInfo = gameState.rankInfo;
    final text = DropGameEngine.buildShareScorecard(
      editionDate: gameState.editionDate,
      score: score,
      totalRounds:
          gameState.rounds.isEmpty ? _results.length : gameState.rounds.length,
      results: _results,
      streak: gameState.stats.streak < 1 ? 1 : gameState.stats.streak,
      rank: rankInfo.current,
      appUrl: EnvConfig.webAppUrl,
    );
    await Share.share(text, subject: 'Daily Drop — Catch the Drop');
  }

  @override
  Widget build(BuildContext context) {
    final gameState = ref.watch(dailyGameProvider);
    final rankInfo = gameState.rankInfo;
    final rounds = gameState.rounds;
    final totalRounds = rounds.isEmpty ? 6 : rounds.length;
    final correctSoFar = _results.where((ok) => ok).length;
    final fillRatio = _phase == _GamePhase.summary
        ? (0.36 + (correctSoFar / totalRounds) * 0.54)
        : (0.18 + (correctSoFar / totalRounds) * 0.66);

    final screenH = MediaQuery.sizeOf(context).height;

    return SafeArea(
      child: Container(
        margin: EdgeInsets.all(SizeConfig.r(10)),
        height: screenH * 0.88,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Color(0xFF061021),
              Color(0xFF0A172E),
              Color(0xFF050C1B),
            ],
          ),
          borderRadius: BorderRadius.circular(SizeConfig.r(30)),
          border: Border.all(
            color: const Color(0xFF38BDF8).withValues(alpha: 0.28),
          ),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF0EA5E9).withValues(alpha: 0.22),
              blurRadius: 32,
              offset: const Offset(0, 12),
            ),
          ],
        ),
        child: Stack(
          children: [
            // Soft cyan atmospheric glow behind canvas
            Positioned(
              top: -SizeConfig.h(60),
              left: 0,
              right: 0,
              child: Container(
                height: SizeConfig.h(200),
                decoration: BoxDecoration(
                  gradient: RadialGradient(
                    colors: [
                      const Color(0xFF0EA5E9).withValues(alpha: 0.22),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
            ),
            // Rising ambient bokeh bubbles
            Positioned.fill(
              child: AmbientOceanBubbles(animation: _ambientController),
            ),

            // Foreground layout
            Column(
              children: [
                _buildTopHudBar(gameState, rankInfo, totalRounds),
                Expanded(
                  child: gameState.isLoading && rounds.isEmpty
                      ? _buildLoadingState()
                      : rounds.isEmpty
                          ? _buildEmptyState()
                          : switch (_phase) {
                              _GamePhase.intro => _buildIntro(gameState, rankInfo),
                              _GamePhase.playing || _GamePhase.feedback =>
                                _buildPlayArena(gameState, fillRatio),
                              _GamePhase.summary => _buildVictorySummary(
                                  gameState,
                                  rankInfo,
                                  correctSoFar,
                                ),
                            },
                ),
              ],
            ),

            // Interactive First-Time Gesture Tutorial Overlay
            if (_showTutorial) Positioned.fill(child: _buildTutorialOverlay()),
          ],
        ),
      ),
    );
  }

  /// Single floating frosted-glass HUD bar matching the video:
  /// [ 🔥 5 ]   💧💧💧💧💧💧   RankName  ×
  Widget _buildTopHudBar(
    DailyGameState gameState,
    DropRankProgress rankInfo,
    int totalRounds,
  ) {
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
              color: Colors.white.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(999),
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.14),
              ),
            ),
            child: Row(
              children: [
                // Left glowing flame streak pill
                Container(
                  padding: EdgeInsets.symmetric(
                    horizontal: SizeConfig.w(8),
                    vertical: SizeConfig.h(3),
                  ),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        const Color(0xFFF97316).withValues(alpha: 0.28),
                        const Color(0xFFFB7185).withValues(alpha: 0.16),
                      ],
                    ),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: const Color(0xFFFB923C).withValues(alpha: 0.45),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text('🔥', style: TextStyle(fontSize: SizeConfig.sp(12))),
                      SizedBox(width: SizeConfig.w(3)),
                      Text(
                        '${gameState.stats.streak}',
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: SizeConfig.sp(12),
                          fontWeight: FontWeight.w800,
                          color: const Color(0xFFFED7AA),
                        ),
                      ),
                    ],
                  ),
                ),

                // Center glossy teardrop pips
                Expanded(
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: List.generate(totalRounds, (i) {
                      TeardropVisualState pipState = TeardropVisualState.pending;
                      if (i < _results.length) {
                        pipState = _results[i]
                            ? TeardropVisualState.correct
                            : TeardropVisualState.wrong;
                      } else if (_phase == _GamePhase.playing &&
                          i == _roundIdx) {
                        pipState = TeardropVisualState.active;
                      }
                      return Padding(
                        padding:
                            EdgeInsets.symmetric(horizontal: SizeConfig.w(2.2)),
                        child: GlossyTeardropIcon(
                          size: SizeConfig.r(13),
                          state: pipState,
                        ),
                      );
                    }),
                  ),
                ),

                // Right Rank Name + close button
                Text(
                  rankInfo.current.name,
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: SizeConfig.sp(11.5),
                    fontWeight: FontWeight.w700,
                    color: const Color(0xFFBAE6FD),
                  ),
                ),
                SizedBox(width: SizeConfig.w(6)),
                GestureDetector(
                  onTap: () => Navigator.of(context).pop(),
                  child: Container(
                    width: SizeConfig.r(26),
                    height: SizeConfig.r(26),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.10),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      LucideIcons.x,
                      size: SizeConfig.r(14),
                      color: Colors.white.withValues(alpha: 0.8),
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

  Widget _buildLoadingState() {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          GlossyTeardropIcon(
            size: SizeConfig.r(38),
            state: TeardropVisualState.active,
          ),
          SizeConfig.verticalSpacer(2.0),
          Text(
            'Distilling today\'s news droplets...',
            style: GoogleFonts.plusJakartaSans(
              fontSize: SizeConfig.sp(13),
              fontWeight: FontWeight.w600,
              color: const Color(0xFFBAE6FD),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Padding(
        padding: EdgeInsets.all(SizeConfig.r(24)),
        child: Text(
          'Today\'s droplets aren\'t ready yet. Check back once stories publish!',
          textAlign: TextAlign.center,
          style: GoogleFonts.plusJakartaSans(
            fontSize: SizeConfig.sp(13.5),
            color: Colors.white.withValues(alpha: 0.8),
          ),
        ),
      ),
    );
  }

  Widget _buildIntro(DailyGameState gameState, DropRankProgress rankInfo) {
    final rounds = gameState.rounds;
    final canResume = gameState.canResume;
    final savedProgress = gameState.savedProgress;

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        SizeConfig.w(16),
        SizeConfig.h(8),
        SizeConfig.w(16),
        SizeConfig.h(16),
      ),
      child: Column(
        children: [
          Text(
            'Catch the Drop',
            style: AppFonts.display(
              size: SizeConfig.sp(26),
              weight: FontWeight.w800,
              color: Colors.white,
            ),
          ),
          SizeConfig.verticalSpacer(0.4),
          Text(
            '60-second daily Fact vs. Myth arcade',
            style: GoogleFonts.plusJakartaSans(
              fontSize: SizeConfig.sp(12),
              color: const Color(0xFF93C5FD),
            ),
          ),
          SizeConfig.verticalSpacer(1.4),

          // Toggle Intro Card vs Top 10 Preview
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _buildPillTab(
                label: '💧 Play',
                active: !_showIntroLeaderboard,
                onTap: () => setState(() => _showIntroLeaderboard = false),
              ),
              SizedBox(width: SizeConfig.w(8)),
              _buildPillTab(
                label: '🏆 Top 10',
                active: _showIntroLeaderboard,
                onTap: () => setState(() => _showIntroLeaderboard = true),
              ),
            ],
          ),
          SizeConfig.verticalSpacer(1.4),

          if (_showIntroLeaderboard)
            _buildFrostedCard(
              child: _buildLeaderboardList(gameState.leaderboard),
            )
          else ...[
            _buildFrostedCard(
              child: Column(
                children: [
                  Text(
                    'Pull Down ↓ to Catch Real News · Swipe ↔ to Burst Myths',
                    textAlign: TextAlign.center,
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: SizeConfig.sp(12.6),
                      fontWeight: FontWeight.w600,
                      height: 1.45,
                      color: Colors.white.withValues(alpha: 0.92),
                    ),
                  ),
                  SizeConfig.verticalSpacer(0.9),
                  GestureDetector(
                    onTap: () => setState(() => _showTutorial = true),
                    child: Container(
                      padding: EdgeInsets.symmetric(
                        horizontal: SizeConfig.w(12),
                        vertical: SizeConfig.h(5),
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.16),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            LucideIcons.helpCircle,
                            size: SizeConfig.r(13),
                            color: const Color(0xFF7DD3FC),
                          ),
                          SizedBox(width: SizeConfig.w(5)),
                          Text(
                            'How to Play',
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: SizeConfig.sp(11),
                              fontWeight: FontWeight.w700,
                              color: const Color(0xFFBAE6FD),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  SizeConfig.verticalSpacer(1.4),
                  Wrap(
                    spacing: SizeConfig.w(8),
                    runSpacing: SizeConfig.h(8),
                    alignment: WrapAlignment.center,
                    children: [
                      _buildRuleChip('+5 XP daily complete'),
                      _buildRuleChip('+1 XP all-correct bonus'),
                      _buildRuleChip('-2 XP missed day'),
                      _buildRuleChip('Resume anytime today'),
                    ],
                  ),
                  SizeConfig.verticalSpacer(1.6),
                  VideoRankTrackBar(
                    rankInfo: rankInfo,
                    totalXp: gameState.stats.totalXp,
                  ),
                ],
              ),
            ),
            SizeConfig.verticalSpacer(1.6),
            AnimatedBuilder(
              animation: _ambientController,
              builder: (context, _) => CrystalTumblerGlass(
                fillRatio: canResume
                    ? (0.20 + (_results.where((r) => r).length / rounds.length) * 0.6)
                    : 0.34,
                wavePhase: _ambientController.value,
                glowIntensity: 0.65,
                width: SizeConfig.w(150),
                height: SizeConfig.h(98),
              ),
            ),
            SizeConfig.verticalSpacer(1.6),
            SizedBox(
              width: double.infinity,
              child: GestureDetector(
                onTap: () => _startOrResumeRun(),
                child: Container(
                  padding: EdgeInsets.symmetric(vertical: SizeConfig.h(14)),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFF34D399), Color(0xFF0EA5E9)],
                    ),
                    borderRadius: BorderRadius.circular(999),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFF10B981).withValues(alpha: 0.35),
                        blurRadius: 16,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    canResume && savedProgress != null
                        ? 'Resume Drop ${savedProgress.roundIdx + 1} / ${rounds.length}'
                        : 'Play Today\'s ${rounds.length} Drops',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: SizeConfig.sp(14.5),
                      fontWeight: FontWeight.w800,
                      color: const Color(0xFF04121F),
                    ),
                  ),
                ),
              ),
            ),
            if (canResume) ...[
              SizeConfig.verticalSpacer(0.8),
              TextButton(
                onPressed: () => _startOrResumeRun(forceFresh: true),
                child: Text(
                  'Restart from Drop 1',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: SizeConfig.sp(12),
                    fontWeight: FontWeight.w600,
                    color: Colors.white.withValues(alpha: 0.65),
                  ),
                ),
              ),
            ],
          ],
        ],
      ),
    );
  }

  /// Active falling droplet + curved crystal glass + Catch/Pop pill controls
  /// + stylized splash / MYTH BUSTED starburst feedback matching the video.
  Widget _buildPlayArena(DailyGameState gameState, double fillRatio) {
    final rounds = gameState.rounds;
    final isFeedback = _phase == _GamePhase.feedback;
    final round = isFeedback ? (_lastRound ?? rounds[_roundIdx]) : rounds[_roundIdx];

    final isCatchSplash = isFeedback && _lastAction == 'catch' && _lastCorrect;
    final isPopBurst = isFeedback && _lastAction == 'pop' && _lastCorrect;
    final isPullIntent =
        !isFeedback && _dragOffset.dy > 18 && _dragOffset.dy >= _dragOffset.dx.abs();
    final isBurstIntent = !isFeedback &&
        _dragOffset.dx.abs() > 18 &&
        _dragOffset.dx.abs() > _dragOffset.dy * 0.85;

    return Padding(
      padding: EdgeInsets.fromLTRB(
        SizeConfig.w(14),
        SizeConfig.h(4),
        SizeConfig.w(14),
        SizeConfig.h(14),
      ),
      child: Column(
        children: [
          // Slim glowing countdown line during active drop
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: AnimatedBuilder(
              animation: _fallController,
              builder: (context, _) => LinearProgressIndicator(
                value: isFeedback ? 0.0 : (1.0 - _fallController.value),
                minHeight: 3,
                backgroundColor: Colors.white.withValues(alpha: 0.08),
                valueColor: const AlwaysStoppedAnimation<Color>(
                  Color(0xFF38BDF8),
                ),
              ),
            ),
          ),

          // Main Gesture-First Falling Stage + Crystal Glass
          Expanded(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onPanUpdate: isFeedback || _showTutorial
                  ? null
                  : (details) {
                      setState(() {
                        _dragOffset = Offset(
                          (_dragOffset.dx + details.delta.dx).clamp(-135.0, 135.0),
                          (_dragOffset.dy + details.delta.dy).clamp(-24.0, 135.0),
                        );
                      });
                    },
              onPanEnd: isFeedback || _showTutorial
                  ? null
                  : (details) {
                      final vx = details.velocity.pixelsPerSecond.dx;
                      final vy = details.velocity.pixelsPerSecond.dy;
                      final dx = _dragOffset.dx;
                      final dy = _dragOffset.dy;

                      if ((dx.abs() >= _swipeBurstThresholdPx || vx.abs() > 420) &&
                          dx.abs() > dy * 0.85) {
                        _submitAnswer('pop');
                        return;
                      }
                      if ((dy >= _pullCatchThresholdPx || vy > 420) &&
                          dy >= dx.abs()) {
                        _submitAnswer('catch');
                        return;
                      }
                      setState(() => _dragOffset = Offset.zero);
                    },
              onPanCancel: () {
                if (mounted) setState(() => _dragOffset = Offset.zero);
              },
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final stageH = constraints.maxHeight;
                  final glassH = (stageH * 0.31).clamp(95.0, 140.0);
                  final glassW = glassH * 1.48;

                  return Stack(
                    alignment: Alignment.center,
                    children: [
                      // Live directional gesture intent badge
                      if (isBurstIntent)
                        Positioned(
                          top: SizeConfig.h(10),
                          child: Container(
                            padding: EdgeInsets.symmetric(
                              horizontal: SizeConfig.w(12),
                              vertical: SizeConfig.h(4),
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF43F5E).withValues(alpha: 0.25),
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(
                                color: const Color(0xFFFB7185).withValues(alpha: 0.55),
                              ),
                            ),
                            child: Text(
                              '← RELEASE TO BURST →',
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: SizeConfig.sp(10.5),
                                fontWeight: FontWeight.w800,
                                color: const Color(0xFFFECDD3),
                              ),
                            ),
                          ),
                        )
                      else if (isPullIntent)
                        Positioned(
                          top: SizeConfig.h(10),
                          child: Container(
                            padding: EdgeInsets.symmetric(
                              horizontal: SizeConfig.w(12),
                              vertical: SizeConfig.h(4),
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFF10B981).withValues(alpha: 0.25),
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(
                                color: const Color(0xFF34D399).withValues(alpha: 0.55),
                              ),
                            ),
                            child: Text(
                              '↓ RELEASE TO CATCH',
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: SizeConfig.sp(10.5),
                                fontWeight: FontWeight.w800,
                                color: const Color(0xFFA7F3D0),
                              ),
                            ),
                          ),
                        ),

                      // Falling Headline Pill + 3D Translucent Droplet following finger drag
                      if (!isFeedback)
                        AnimatedBuilder(
                          animation: _fallController,
                          builder: (context, _) {
                            final maxFall =
                                (stageH - glassH - 135).clamp(24.0, 220.0);
                            final top = 12.0 + _fallController.value * maxFall;
                            return Positioned(
                              top: top,
                              left: SizeConfig.w(6),
                              right: SizeConfig.w(6),
                              child: Transform.translate(
                                offset: _dragOffset,
                                child: Transform.rotate(
                                  angle: _dragOffset.dx * 0.0018,
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      ClipRRect(
                                        borderRadius: BorderRadius.circular(
                                          SizeConfig.r(22),
                                        ),
                                        child: BackdropFilter(
                                          filter: ImageFilter.blur(
                                            sigmaX: 14,
                                            sigmaY: 14,
                                          ),
                                          child: Container(
                                            width: double.infinity,
                                            padding: EdgeInsets.symmetric(
                                              horizontal: SizeConfig.w(16),
                                              vertical: SizeConfig.h(12),
                                            ),
                                            decoration: BoxDecoration(
                                              color: isBurstIntent
                                                  ? const Color(0xFFF43F5E)
                                                      .withValues(alpha: 0.24)
                                                  : isPullIntent
                                                      ? const Color(0xFF10B981)
                                                          .withValues(alpha: 0.24)
                                                      : const Color(0xFF0F1F3D)
                                                          .withValues(alpha: 0.78),
                                              borderRadius: BorderRadius.circular(
                                                SizeConfig.r(22),
                                              ),
                                              border: Border.all(
                                                color: isBurstIntent
                                                    ? const Color(0xFFFB7185)
                                                    : isPullIntent
                                                        ? const Color(0xFF34D399)
                                                        : const Color(0xFF38BDF8)
                                                            .withValues(alpha: 0.36),
                                              ),
                                              boxShadow: [
                                                BoxShadow(
                                                  color: const Color(0xFF0EA5E9)
                                                      .withValues(alpha: 0.18),
                                                  blurRadius: 20,
                                                  offset: const Offset(0, 8),
                                                ),
                                              ],
                                            ),
                                            child: Column(
                                              children: [
                                                Text(
                                                  'DROP ${_roundIdx + 1} / ${rounds.length} · ${round.sourceTag}',
                                                  style: GoogleFonts.plusJakartaSans(
                                                    fontSize: SizeConfig.sp(9.8),
                                                    fontWeight: FontWeight.w800,
                                                    letterSpacing: 0.9,
                                                    color: const Color(0xFF7DD3FC),
                                                  ),
                                                ),
                                                SizedBox(height: SizeConfig.h(5)),
                                                Text(
                                                  round.claim,
                                                  textAlign: TextAlign.center,
                                                  style: GoogleFonts.plusJakartaSans(
                                                    fontSize: SizeConfig.sp(14.2),
                                                    fontWeight: FontWeight.w700,
                                                    height: 1.32,
                                                    color: Colors.white,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                      ),
                                      SizedBox(height: SizeConfig.h(10)),
                                      GlossyTeardropIcon(
                                        size: SizeConfig.r(44),
                                        state: TeardropVisualState.active,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            );
                          },
                        ),

                      // Minimal punchy arcade feedback flash — NO explanation paragraph!
                      if (isFeedback)
                        Positioned(
                          top: stageH * 0.22,
                          left: SizeConfig.w(10),
                          right: SizeConfig.w(10),
                          child: Center(
                            child: isPopBurst
                                ? AnimatedBuilder(
                                    animation: _fxController,
                                    builder: (context, _) => SizedBox(
                                      height: SizeConfig.h(120),
                                      child: Stack(
                                        alignment: Alignment.center,
                                        children: [
                                          MythBustedBurst(
                                            progress: _fxController.value,
                                            size: SizeConfig.r(170),
                                          ),
                                          _buildFeedbackBadge(round),
                                        ],
                                      ),
                                    ),
                                  )
                                : _buildFeedbackBadge(round),
                          ),
                        ),

                      // Bottom Curved Translucent Crystal Tumbler Glass
                      Positioned(
                        bottom: SizeConfig.h(6),
                        child: AnimatedBuilder(
                          animation: Listenable.merge([
                            _ambientController,
                            _fxController,
                          ]),
                          builder: (context, _) => CrystalTumblerGlass(
                            fillRatio: fillRatio,
                            wavePhase: _ambientController.value,
                            splashProgress:
                                isCatchSplash ? _fxController.value : 0.0,
                            glowIntensity:
                                isFeedback && _lastCorrect ? 0.95 : 0.55,
                            width: glassW,
                            height: glassH,
                          ),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ),

          SizeConfig.verticalSpacer(0.8),

          // Subtle gesture hint pills (also tappable as fallback)
          if (!isFeedback)
            Row(
              children: [
                Expanded(
                  child: GestureDetector(
                    onTap: () => _submitAnswer('catch'),
                    child: Container(
                      padding: EdgeInsets.symmetric(vertical: SizeConfig.h(10)),
                      decoration: BoxDecoration(
                        color: const Color(0xFF10B981).withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: const Color(0xFF34D399).withValues(alpha: 0.40),
                        ),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        '↓ Pull Down · Catch',
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: SizeConfig.sp(12),
                          fontWeight: FontWeight.w700,
                          color: const Color(0xFFA7F3D0),
                        ),
                      ),
                    ),
                  ),
                ),
                SizedBox(width: SizeConfig.w(10)),
                Expanded(
                  child: GestureDetector(
                    onTap: () => _submitAnswer('pop'),
                    child: Container(
                      padding: EdgeInsets.symmetric(vertical: SizeConfig.h(10)),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF43F5E).withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: const Color(0xFFFB7185).withValues(alpha: 0.40),
                        ),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        '↔ Swipe · Burst',
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: SizeConfig.sp(12),
                          fontWeight: FontWeight.w700,
                          color: const Color(0xFFFECDD3),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            )
          else
            SizedBox(height: SizeConfig.h(38)),
        ],
      ),
    );
  }

  Widget _buildFeedbackBadge(GameRound round) {
    final String label;
    final Color textColor;

    if (_lastCorrect && _lastAction == 'pop') {
      label = 'BUSTED!';
      textColor = Colors.white;
    } else if (_lastCorrect && _lastAction == 'catch') {
      label = 'CAUGHT!';
      textColor = const Color(0xFF67E8F9);
    } else if (round.isReal) {
      label = 'THAT WAS REAL';
      textColor = const Color(0xFFFDA4AF);
    } else {
      label = 'THAT WAS A MYTH';
      textColor = const Color(0xFFFDA4AF);
    }

    return Text(
      label,
      textAlign: TextAlign.center,
      style: AppFonts.display(
        size: SizeConfig.sp(30),
        weight: FontWeight.w900,
        color: textColor,
      ).copyWith(
        shadows: [
          Shadow(
            color: textColor.withValues(alpha: 0.65),
            blurRadius: 20,
          ),
        ],
      ),
    );
  }

  Widget _buildTutorialOverlay() {
    return Container(
      color: const Color(0xFF050C1B).withValues(alpha: 0.96),
      padding: EdgeInsets.all(SizeConfig.r(20)),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'HOW TO PLAY',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: SizeConfig.sp(11.5),
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.0,
                  color: const Color(0xFF7DD3FC),
                ),
              ),
              GestureDetector(
                onTap: _dismissTutorial,
                child: Container(
                  width: SizeConfig.r(30),
                  height: SizeConfig.r(30),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.10),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    LucideIcons.x,
                    size: SizeConfig.r(15),
                    color: Colors.white,
                  ),
                ),
              ),
            ],
          ),
          const Spacer(),
          Text(
            'Catch Real News.\nBurst Myths.',
            textAlign: TextAlign.center,
            style: AppFonts.display(
              size: SizeConfig.sp(24),
              weight: FontWeight.w900,
              color: Colors.white,
            ),
          ),
          SizeConfig.verticalSpacer(2.2),
          Container(
            padding: EdgeInsets.all(SizeConfig.r(14)),
            decoration: BoxDecoration(
              color: const Color(0xFF10B981).withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(SizeConfig.r(18)),
              border: Border.all(
                color: const Color(0xFF34D399).withValues(alpha: 0.42),
              ),
            ),
            child: Row(
              children: [
                Container(
                  width: SizeConfig.r(44),
                  height: SizeConfig.r(44),
                  decoration: BoxDecoration(
                    color: const Color(0xFF10B981).withValues(alpha: 0.22),
                    borderRadius: BorderRadius.circular(SizeConfig.r(14)),
                  ),
                  child: Icon(
                    Icons.arrow_downward_rounded,
                    size: SizeConfig.r(24),
                    color: const Color(0xFF6EE7B7),
                  ),
                ),
                SizedBox(width: SizeConfig.w(12)),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Pull Down ↓ to Catch',
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: SizeConfig.sp(13.5),
                          fontWeight: FontWeight.w800,
                          color: const Color(0xFFA7F3D0),
                        ),
                      ),
                      SizedBox(height: SizeConfig.h(3)),
                      Text(
                        'Think the falling headline is Real News? Pull the drop down into the crystal glass!',
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: SizeConfig.sp(11.5),
                          height: 1.4,
                          color: Colors.white.withValues(alpha: 0.8),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          SizeConfig.verticalSpacer(1.4),
          Container(
            padding: EdgeInsets.all(SizeConfig.r(14)),
            decoration: BoxDecoration(
              color: const Color(0xFFF43F5E).withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(SizeConfig.r(18)),
              border: Border.all(
                color: const Color(0xFFFB7185).withValues(alpha: 0.42),
              ),
            ),
            child: Row(
              children: [
                Container(
                  width: SizeConfig.r(44),
                  height: SizeConfig.r(44),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF43F5E).withValues(alpha: 0.22),
                    borderRadius: BorderRadius.circular(SizeConfig.r(14)),
                  ),
                  child: Icon(
                    Icons.swap_horiz_rounded,
                    size: SizeConfig.r(24),
                    color: const Color(0xFFFDA4AF),
                  ),
                ),
                SizedBox(width: SizeConfig.w(12)),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Swipe Left or Right ↔ to Burst',
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: SizeConfig.sp(13.5),
                          fontWeight: FontWeight.w800,
                          color: const Color(0xFFFECDD3),
                        ),
                      ),
                      SizedBox(height: SizeConfig.h(3)),
                      Text(
                        'Spotted a Fake Myth? Swipe the drop sideways to burst it before it lands!',
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: SizeConfig.sp(11.5),
                          height: 1.4,
                          color: Colors.white.withValues(alpha: 0.8),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          SizeConfig.verticalSpacer(1.6),
          Text(
            '+5 XP daily complete · +1 XP all correct · -2 XP missed day.\nRead today\'s real stories after the game!',
            textAlign: TextAlign.center,
            style: GoogleFonts.plusJakartaSans(
              fontSize: SizeConfig.sp(11),
              height: 1.45,
              color: Colors.white.withValues(alpha: 0.62),
            ),
          ),
          const Spacer(),
          SizedBox(
            width: double.infinity,
            child: GestureDetector(
              onTap: _dismissTutorial,
              child: Container(
                padding: EdgeInsets.symmetric(vertical: SizeConfig.h(14)),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF34D399), Color(0xFF0EA5E9)],
                  ),
                  borderRadius: BorderRadius.circular(999),
                ),
                alignment: Alignment.center,
                child: Text(
                  'Got it — Let\'s Play!',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: SizeConfig.sp(14.5),
                    fontWeight: FontWeight.w800,
                    color: const Color(0xFF04121F),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Victory screen faithfully matching frame 00:09 of the concept video
  /// plus Score | Top 10 | Stories tabs above the radiant turquoise glass.
  Widget _buildVictorySummary(
    DailyGameState gameState,
    DropRankProgress rankInfo,
    int score,
  ) {
    final rounds = gameState.rounds;
    final total = rounds.isEmpty ? _results.length : rounds.length;
    final isPerfect = total > 0 && score >= total;
    final xpAwarded = DropGameEngine.calculateRunXp(score, total);

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        SizeConfig.w(16),
        SizeConfig.h(6),
        SizeConfig.w(16),
        SizeConfig.h(16),
      ),
      child: Column(
        children: [
          Text(
            isPerfect ? 'Victory' : 'Daily Complete',
            style: AppFonts.display(
              size: SizeConfig.sp(28),
              weight: FontWeight.w900,
              color: Colors.white,
            ),
          ),
          SizeConfig.verticalSpacer(1.0),

          // Clean tabs: Score | Top 10 | Stories
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _buildPillTab(
                label: 'Score',
                active: _summaryTab == _SummaryTab.score,
                onTap: () => setState(() => _summaryTab = _SummaryTab.score),
              ),
              SizedBox(width: SizeConfig.w(6)),
              _buildPillTab(
                label: '🏆 Top 10',
                active: _summaryTab == _SummaryTab.leaderboard,
                onTap: () =>
                    setState(() => _summaryTab = _SummaryTab.leaderboard),
              ),
              SizedBox(width: SizeConfig.w(6)),
              _buildPillTab(
                label: 'Real News',
                active: _summaryTab == _SummaryTab.stories,
                onTap: () => setState(() => _summaryTab = _SummaryTab.stories),
              ),
            ],
          ),
          SizeConfig.verticalSpacer(1.2),

          _buildFrostedCard(
            child: switch (_summaryTab) {
              _SummaryTab.score => Column(
                  children: [
                    // 6 glowing teardrops row
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: _results.map((ok) {
                        return Padding(
                          padding: EdgeInsets.symmetric(
                            horizontal: SizeConfig.w(3.5),
                          ),
                          child: GlossyTeardropIcon(
                            size: SizeConfig.r(20),
                            state: ok
                                ? TeardropVisualState.correct
                                : TeardropVisualState.wrong,
                          ),
                        );
                      }).toList(),
                    ),
                    SizeConfig.verticalSpacer(1.0),
                    Text(
                      '$score/$total',
                      style: AppFonts.display(
                        size: SizeConfig.sp(30),
                        weight: FontWeight.w900,
                        color: Colors.white,
                      ),
                    ),
                    SizeConfig.verticalSpacer(0.4),
                    Container(
                      padding: EdgeInsets.symmetric(
                        horizontal: SizeConfig.w(12),
                        vertical: SizeConfig.h(4),
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFF0EA5E9).withValues(alpha: 0.22),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: const Color(0xFF38BDF8).withValues(alpha: 0.45),
                        ),
                      ),
                      child: Text(
                        _isPracticeReplay
                            ? 'Practice Replay · Daily XP already claimed'
                            : isPerfect
                                ? '+$xpAwarded XP (+5 daily · +1 perfect bonus)'
                                : '+$xpAwarded XP (daily complete)',
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: SizeConfig.sp(11),
                          fontWeight: FontWeight.w700,
                          color: const Color(0xFF7DD3FC),
                        ),
                      ),
                    ),
                    SizeConfig.verticalSpacer(1.6),
                    VideoRankTrackBar(
                      rankInfo: rankInfo,
                      totalXp: gameState.stats.totalXp,
                    ),
                    if (gameState.stats.missedDaysPenalty > 0) ...[
                      SizeConfig.verticalSpacer(0.8),
                      Text(
                        'Includes -${gameState.stats.missedDaysPenalty} XP from missed days (-2 XP/day)',
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: SizeConfig.sp(10),
                          color: const Color(0xFFFDA4AF),
                        ),
                      ),
                    ],
                    SizeConfig.verticalSpacer(1.6),
                    Row(
                      children: [
                        Expanded(
                          child: GestureDetector(
                            onTap: _shareScorecard,
                            child: Container(
                              padding: EdgeInsets.symmetric(
                                vertical: SizeConfig.h(12),
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(999),
                                border: Border.all(
                                  color: Colors.white.withValues(alpha: 0.28),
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
                          onTap: () => _startOrResumeRun(forceFresh: true),
                          child: Container(
                            padding: EdgeInsets.symmetric(
                              horizontal: SizeConfig.w(16),
                              vertical: SizeConfig.h(12),
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.06),
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.14),
                              ),
                            ),
                            child: Text(
                              'Replay',
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: SizeConfig.sp(12.5),
                                fontWeight: FontWeight.w700,
                                color: const Color(0xFFBAE6FD),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (rounds.any((r) => r.isReal)) ...[
                      SizeConfig.verticalSpacer(1.2),
                      GestureDetector(
                        onTap: () =>
                            setState(() => _summaryTab = _SummaryTab.stories),
                        child: Container(
                          width: double.infinity,
                          padding: EdgeInsets.symmetric(
                            vertical: SizeConfig.h(10),
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFF0EA5E9).withValues(alpha: 0.16),
                            borderRadius: BorderRadius.circular(SizeConfig.r(14)),
                            border: Border.all(
                              color:
                                  const Color(0xFF38BDF8).withValues(alpha: 0.4),
                            ),
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            '📰 Read Today\'s Real Stories →',
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: SizeConfig.sp(12),
                              fontWeight: FontWeight.w800,
                              color: const Color(0xFFBAE6FD),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              _SummaryTab.leaderboard =>
                _buildLeaderboardList(gameState.leaderboard),
              _SummaryTab.stories => _buildStoriesRecap(rounds),
            },
          ),

          SizeConfig.verticalSpacer(1.4),

          // Radiant turquoise filled crystal tumbler glass below the Victory card
          AnimatedBuilder(
            animation: _ambientController,
            builder: (context, _) => CrystalTumblerGlass(
              fillRatio: (0.40 + (score / total) * 0.52).clamp(0.38, 0.92),
              wavePhase: _ambientController.value,
              glowIntensity: 1.0,
              width: SizeConfig.w(165),
              height: SizeConfig.h(106),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLeaderboardList(List<LeaderboardEntry> leaderboard) {
    if (leaderboard.isEmpty) {
      return Padding(
        padding: EdgeInsets.symmetric(vertical: SizeConfig.h(20)),
        child: Text(
          'Complete today\'s game to appear on the Top 10 leaderboard!',
          textAlign: TextAlign.center,
          style: GoogleFonts.plusJakartaSans(
            fontSize: SizeConfig.sp(12),
            color: Colors.white.withValues(alpha: 0.72),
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
                color: Colors.white,
              ),
            ),
            Text(
              'Net XP · Privacy-safe',
              style: GoogleFonts.plusJakartaSans(
                fontSize: SizeConfig.sp(10),
                color: const Color(0xFF7DD3FC),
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

          return Container(
            margin: EdgeInsets.only(bottom: SizeConfig.h(7)),
            padding: EdgeInsets.symmetric(
              horizontal: SizeConfig.w(10),
              vertical: SizeConfig.h(8),
            ),
            decoration: BoxDecoration(
              color: entry.isMe
                  ? const Color(0xFF0EA5E9).withValues(alpha: 0.22)
                  : Colors.white.withValues(alpha: 0.05),
              borderRadius: BorderRadius.circular(SizeConfig.r(14)),
              border: Border.all(
                color: entry.isMe
                    ? const Color(0xFF38BDF8).withValues(alpha: 0.55)
                    : Colors.white.withValues(alpha: 0.08),
              ),
            ),
            child: Row(
              children: [
                SizedBox(
                  width: SizeConfig.w(28),
                  child: Text(
                    badge,
                    textAlign: TextAlign.center,
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: SizeConfig.sp(i < 3 ? 15 : 11.5),
                      fontWeight: FontWeight.w800,
                      color: const Color(0xFFBAE6FD),
                    ),
                  ),
                ),
                SizedBox(width: SizeConfig.w(6)),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        entry.isMe
                            ? '${entry.displayName} (You)'
                            : entry.displayName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: SizeConfig.sp(12.2),
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                      Text(
                        '${entryRank.emoji} ${entryRank.name} · 🔥 ${entry.streak}d',
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: SizeConfig.sp(10),
                          color: const Color(0xFF93C5FD),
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
                    color: Colors.white.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    '${entry.totalXp} XP',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: SizeConfig.sp(11.5),
                      fontWeight: FontWeight.w800,
                      color: const Color(0xFF67E8F9),
                    ),
                  ),
                ),
              ],
            ),
          );
        }),
      ],
    );
  }

  Widget _buildStoriesRecap(List<GameRound> rounds) {
    final realRounds = rounds.where((r) => r.isReal).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '📰 Today\'s Real Stories — Tap to Read',
          style: GoogleFonts.plusJakartaSans(
            fontSize: SizeConfig.sp(12),
            fontWeight: FontWeight.w800,
            color: const Color(0xFFBAE6FD),
          ),
        ),
        SizeConfig.verticalSpacer(1.0),
        ...realRounds.map((round) {
          return Container(
            margin: EdgeInsets.only(bottom: SizeConfig.h(8)),
            padding: EdgeInsets.all(SizeConfig.r(12)),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.06),
              borderRadius: BorderRadius.circular(SizeConfig.r(16)),
              border: Border.all(
                color: const Color(0xFF38BDF8).withValues(alpha: 0.24),
              ),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: EdgeInsets.symmetric(
                          horizontal: SizeConfig.w(7),
                          vertical: SizeConfig.h(2),
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFF10B981).withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          'REAL · ${round.sourceTag}',
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: SizeConfig.sp(9.5),
                            fontWeight: FontWeight.w800,
                            color: const Color(0xFF6EE7B7),
                          ),
                        ),
                      ),
                      SizeConfig.verticalSpacer(0.6),
                      Text(
                        round.claim,
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: SizeConfig.sp(12.2),
                          fontWeight: FontWeight.w700,
                          height: 1.35,
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ),
                ),
                SizedBox(width: SizeConfig.w(10)),
                GestureDetector(
                  onTap: () {
                    Navigator.of(context).pop();
                    if (round.dropId != null && widget.onJumpToDrop != null) {
                      widget.onJumpToDrop!(round.dropId!);
                    }
                  },
                  child: Container(
                    padding: EdgeInsets.symmetric(
                      horizontal: SizeConfig.w(11),
                      vertical: SizeConfig.h(7),
                    ),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFF38BDF8), Color(0xFF22D3EE)],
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
          );
        }),
      ],
    );
  }

  Widget _buildFrostedCard({
    required Widget child,
    EdgeInsetsGeometry? padding,
  }) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(SizeConfig.r(24)),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
        child: Container(
          width: double.infinity,
          padding: padding ?? EdgeInsets.all(SizeConfig.r(16)),
          decoration: BoxDecoration(
            color: const Color(0xFF0E1E3A).withValues(alpha: 0.68),
            borderRadius: BorderRadius.circular(SizeConfig.r(24)),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.14),
            ),
          ),
          child: child,
        ),
      ),
    );
  }

  Widget _buildPillTab({
    required String label,
    required bool active,
    required VoidCallback onTap,
  }) {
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
              ? const Color(0xFF0EA5E9).withValues(alpha: 0.30)
              : Colors.white.withValues(alpha: 0.06),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: active
                ? const Color(0xFF38BDF8).withValues(alpha: 0.65)
                : Colors.white.withValues(alpha: 0.12),
          ),
        ),
        child: Text(
          label,
          style: GoogleFonts.plusJakartaSans(
            fontSize: SizeConfig.sp(11.5),
            fontWeight: FontWeight.w700,
            color: active ? Colors.white : Colors.white.withValues(alpha: 0.68),
          ),
        ),
      ),
    );
  }

  Widget _buildRuleChip(String text) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: SizeConfig.w(10),
        vertical: SizeConfig.h(4),
      ),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.12),
        ),
      ),
      child: Text(
        text,
        style: GoogleFonts.plusJakartaSans(
          fontSize: SizeConfig.sp(10.2),
          fontWeight: FontWeight.w600,
          color: const Color(0xFFBAE6FD),
        ),
      ),
    );
  }
}
