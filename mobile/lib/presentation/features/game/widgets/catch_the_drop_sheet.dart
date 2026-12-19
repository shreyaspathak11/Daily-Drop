import 'dart:async';
import 'dart:ui';

import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:share_plus/share_plus.dart';

import 'package:daily_drop/core/animations/motion_curves.dart';
import 'package:daily_drop/core/config/env_config.dart';
import 'package:daily_drop/core/constants/route_names.dart';
import 'package:daily_drop/core/constants/storage_keys.dart';
import 'package:daily_drop/core/theme/app_theme.dart';
import 'package:daily_drop/core/utils/size_config.dart';
import 'package:daily_drop/data/providers/app_providers.dart';
import 'package:daily_drop/domain/entities/game_entity.dart';
import 'package:daily_drop/domain/entities/preferences_entity.dart';
import 'package:daily_drop/presentation/features/game/audio/catch_the_drop_audio.dart';
import 'package:daily_drop/presentation/features/game/controller/game_controller.dart';
import 'package:daily_drop/presentation/features/game/engine/catch_the_drop_flame_game.dart';
import 'package:daily_drop/presentation/features/game/widgets/game_arcade_painters.dart';
import 'package:daily_drop/presentation/features/game/widgets/game_hud_bar.dart';
import 'package:daily_drop/presentation/features/game/widgets/game_intro_overlay.dart';
import 'package:daily_drop/presentation/features/game/widgets/game_tutorial_overlay.dart';
import 'package:daily_drop/presentation/features/game/widgets/game_victory_overlay.dart';

Future<void> showCatchTheDropSheet(
  BuildContext context, {
  ValueChanged<String>? onJumpToDrop,
}) {
  return Navigator.of(context, rootNavigator: true).push<void>(
    PageRouteBuilder<void>(
      opaque: true,
      transitionDuration: const Duration(milliseconds: 260),
      reverseTransitionDuration: const Duration(milliseconds: 200),
      pageBuilder: (_, __, ___) => CatchTheDropScreen(
        onJumpToDrop: onJumpToDrop,
      ),
      transitionsBuilder: (_, animation, __, child) {
        final curved = CurvedAnimation(
          parent: animation,
          curve: Curves.easeOutCubic,
        );
        return FadeTransition(
          opacity: curved,
          child: ScaleTransition(
            scale: Tween<double>(begin: 0.96, end: 1.0).animate(curved),
            child: child,
          ),
        );
      },
    ),
  );
}

enum _GamePhase { intro, playing, feedback, summary }

class CatchTheDropScreen extends ConsumerStatefulWidget {
  const CatchTheDropScreen({super.key, this.onJumpToDrop});

  final ValueChanged<String>? onJumpToDrop;

  @override
  ConsumerState<CatchTheDropScreen> createState() => _CatchTheDropScreenState();
}

class _CatchTheDropScreenState extends ConsumerState<CatchTheDropScreen> {
  late final CatchTheDropFlameGame _flameGame;
  late final CatchTheDropAudioEngine _audioEngine;

  _GamePhase _phase = _GamePhase.intro;
  bool _showTutorial = false;
  bool _syncedInitialPhase = false;
  bool _isPracticeReplay = false;
  bool _soundMuted = false;

  int _roundIdx = 0;
  List<bool> _results = [];
  String _feedbackLabel = '';
  Color _feedbackColor = const Color(0xFF67E8F9);
  Timer? _autoAdvanceTimer;

  @override
  void initState() {
    super.initState();
    _soundMuted =
        ref.read(sharedPrefsProvider).getBool(StorageKeys.gameSoundMuted) ==
            true;
    _audioEngine = CatchTheDropAudioEngine(initialMuted: _soundMuted);
    _flameGame = CatchTheDropFlameGame(
      onRoundResolved: _handleFlameOutcome,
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

  @override
  void dispose() {
    _autoAdvanceTimer?.cancel();
    _audioEngine.dispose();
    super.dispose();
  }

  void _toggleSoundMute() {
    MotionCurves.tapTick();
    final nextMuted = !_soundMuted;
    setState(() => _soundMuted = nextMuted);
    ref.read(sharedPrefsProvider).setBool(StorageKeys.gameSoundMuted, nextMuted);
    _audioEngine.setMuted(nextMuted);
  }

  void _syncPhaseFromState(DailyGameState gameState) {
    if (!gameState.hasLoaded || gameState.rounds.isEmpty) return;
    _syncedInitialPhase = true;
    final total = gameState.rounds.length;

    if (gameState.stats.playedToday && gameState.stats.todayResults.isNotEmpty) {
      _results = List<bool>.from(gameState.stats.todayResults);
      _phase = _GamePhase.summary;
      final score = _results.where((ok) => ok).length;
      _flameGame.setIdleMode(fillRatio: 0.42 + (score / total) * 0.50);
    } else if (gameState.canResume && gameState.savedProgress != null) {
      _roundIdx = gameState.savedProgress!.roundIdx;
      _results = List<bool>.from(gameState.savedProgress!.results);
      _phase = _GamePhase.intro;
      final score = _results.where((ok) => ok).length;
      _flameGame.setIdleMode(fillRatio: 0.24 + (score / total) * 0.56);
    } else {
      _roundIdx = 0;
      _results = [];
      _phase = _GamePhase.intro;
      _flameGame.setIdleMode(fillRatio: 0.30);
    }
  }

  void _startOrResumeRun({bool forceFresh = false}) {
    MotionCurves.impactLight();
    _autoAdvanceTimer?.cancel();
    final gameState = ref.read(dailyGameProvider);
    final controller = ref.read(dailyGameProvider.notifier);
    final shouldResume = !forceFresh && gameState.canResume;
    final tutorialSeen =
        ref.read(sharedPrefsProvider).getBool(StorageKeys.gameTutorialSeen) ==
            true;

    if (forceFresh) {
      controller.clearMidGameProgress();
    }

    setState(() {
      _isPracticeReplay = gameState.stats.playedToday;
      if (shouldResume && gameState.savedProgress != null) {
        _roundIdx = gameState.savedProgress!.roundIdx;
        _results = List<bool>.from(gameState.savedProgress!.results);
      } else {
        _roundIdx = 0;
        _results = [];
      }
      _phase = _GamePhase.playing;
      _showTutorial = !tutorialSeen;
    });

    final total = gameState.rounds.isEmpty ? 6 : gameState.rounds.length;
    final correctSoFar = _results.where((ok) => ok).length;
    _flameGame.setFillRatio(0.20 + (correctSoFar / total) * 0.68);
    _flameGame.setPaused(!tutorialSeen);
    _flameGame.spawnDrop(durationSeconds: _durationForRound(_roundIdx));
    if (tutorialSeen) {
      _audioEngine.startMusic();
      _audioEngine.playSpawn();
    }
  }

  double _durationForRound(int index) => (6.0 - index * 0.24).clamp(4.7, 6.0);

  void _dismissTutorial() {
    MotionCurves.tapTick();
    ref.read(sharedPrefsProvider).setBool(StorageKeys.gameTutorialSeen, true);
    setState(() => _showTutorial = false);
    _flameGame.setPaused(false);
    if (_phase == _GamePhase.playing) {
      _audioEngine.startMusic();
      _audioEngine.playSpawn();
    }
  }

  void _handleFlameOutcome(DropActionOutcome outcome) {
    if (!mounted || _phase != _GamePhase.playing) return;
    final gameState = ref.read(dailyGameProvider);
    if (_roundIdx >= gameState.rounds.length) return;
    final round = gameState.rounds[_roundIdx];

    final bool correct = switch (outcome) {
      DropActionOutcome.caught => round.isReal,
      DropActionOutcome.burst => !round.isReal,
      DropActionOutcome.missed => false,
    };

    if (outcome == DropActionOutcome.caught) {
      _audioEngine.playCatch(correct);
    } else if (outcome == DropActionOutcome.burst) {
      _audioEngine.playBurst(correct);
    } else {
      _audioEngine.playMiss();
    }

    if (correct) {
      MotionCurves.impactLight();
    } else {
      MotionCurves.tapTick();
    }

    final nextResults = [..._results, correct];
    final total = gameState.rounds.length;
    final correctCount = nextResults.where((ok) => ok).length;

    // Update fixed crystal glass water fill smoothly on caught real drops
    _flameGame.setFillRatio(0.20 + (correctCount / total) * 0.68);

    // Save same-day mid-game progress for instant resume later today
    if (!_isPracticeReplay && _roundIdx + 1 < total) {
      ref.read(dailyGameProvider.notifier).recordMidGameProgress(
            nextRoundIdx: _roundIdx + 1,
            results: nextResults,
          );
    }

    // Minimal punchy arcade text — NO explanation wall during gameplay!
    final isLightTheme =
        ref.read(preferencesProvider).theme == AppThemeMode.light;
    final String label;
    final Color color;
    if (correct && outcome == DropActionOutcome.caught) {
      label = 'CAUGHT!';
      color = isLightTheme
          ? const Color(0xFF0284C7)
          : const Color(0xFF67E8F9);
    } else if (correct && outcome == DropActionOutcome.burst) {
      label = 'BUSTED!';
      color = isLightTheme ? const Color(0xFF0F172A) : Colors.white;
    } else if (round.isReal) {
      label = 'THAT WAS REAL';
      color = isLightTheme
          ? const Color(0xFFE11D48)
          : const Color(0xFFFDA4AF);
    } else {
      label = 'THAT WAS A MYTH';
      color = isLightTheme
          ? const Color(0xFFE11D48)
          : const Color(0xFFFDA4AF);
    }

    setState(() {
      _results = nextResults;
      _feedbackLabel = label;
      _feedbackColor = color;
      _phase = _GamePhase.feedback;
    });

    // Auto-advance seamlessly to the next drop
    _autoAdvanceTimer?.cancel();
    _autoAdvanceTimer = Timer(const Duration(milliseconds: 900), () {
      if (!mounted) return;
      _advanceToNextDrop();
    });
  }

  Future<void> _advanceToNextDrop() async {
    final gameState = ref.read(dailyGameProvider);
    final nextIdx = _roundIdx + 1;
    if (nextIdx >= gameState.rounds.length) {
      final score = _results.where((ok) => ok).length;
      final total =
          gameState.rounds.isEmpty ? _results.length : gameState.rounds.length;

      setState(() => _phase = _GamePhase.summary);
      _audioEngine.stopMusic();
      _audioEngine.playVictory(isPerfect: total > 0 && score >= total);
      _flameGame.setIdleMode(
        fillRatio: (0.42 + (score / total) * 0.50).clamp(0.42, 0.92),
      );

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
        _phase = _GamePhase.playing;
      });
      _flameGame.setPaused(false);
      _flameGame.spawnDrop(durationSeconds: _durationForRound(nextIdx));
      _audioEngine.playSpawn();
    }
  }

  Future<void> _shareScorecard() async {
    MotionCurves.tapTick();
    final gameState = ref.read(dailyGameProvider);
    final score = _results.where((ok) => ok).length;
    final text = DropGameEngine.buildShareScorecard(
      editionDate: gameState.editionDate,
      score: score,
      totalRounds:
          gameState.rounds.isEmpty ? _results.length : gameState.rounds.length,
      results: _results,
      streak: gameState.stats.streak < 1 ? 1 : gameState.stats.streak,
      rank: gameState.rankInfo.current,
      appUrl: EnvConfig.webAppUrl,
    );
    await Share.share(text, subject: 'Daily Drop — Catch the Drop');
  }

  @override
  Widget build(BuildContext context) {
    final gameState = ref.watch(dailyGameProvider);
    final themeMode = ref.watch(preferencesProvider.select((p) => p.theme));
    final isLight = themeMode == AppThemeMode.light;
    final isAmoled = themeMode == AppThemeMode.amoled;
    _flameGame.setThemeMode(themeMode);

    final rounds = gameState.rounds;
    final totalRounds = rounds.isEmpty ? 6 : rounds.length;
    final currentRound =
        (_roundIdx >= 0 && _roundIdx < rounds.length) ? rounds[_roundIdx] : null;
    final screenH = MediaQuery.sizeOf(context).height;
    final topPad = MediaQuery.paddingOf(context).top;

    final scaffoldBg = isLight
        ? const Color(0xFFF0F9FF)
        : isAmoled
            ? DailyDropColors.amoledBg
            : const Color(0xFF050C1B);

    final stageDecoration = isAmoled
        ? const BoxDecoration(color: DailyDropColors.amoledBg)
        : BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: isLight
                  ? const [
                      Color(0xFFF0F9FF),
                      Color(0xFFE0F2FE),
                      Color(0xFFDBEAFE),
                    ]
                  : const [
                      Color(0xFF061021),
                      Color(0xFF0A172E),
                      Color(0xFF050C1B),
                    ],
            ),
          );

    return Scaffold(
      backgroundColor: scaffoldBg,
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: stageDecoration,
        child: Stack(
          children: [
            // Soft cyan atmospheric top glow (omitted on AMOLED for true pitch-black)
            if (!isAmoled)
              Positioned(
                top: -SizeConfig.h(60),
                left: 0,
                right: 0,
                child: IgnorePointer(
                  child: Container(
                    height: SizeConfig.h(220),
                    decoration: BoxDecoration(
                      gradient: RadialGradient(
                        colors: [
                          const Color(0xFF0EA5E9)
                              .withValues(alpha: isLight ? 0.16 : 0.24),
                          Colors.transparent,
                        ],
                      ),
                    ),
                  ),
                ),
              ),

            // 1. PERSISTENT FULL-SCREEN 60FPS FLAME ENGINE CANVAS (Fixed Crystal Glass + Falling Drop + Hydro Ripple)
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onPanStart: (details) =>
                    _flameGame.handlePointerDown(details.localPosition),
                onPanUpdate: (details) =>
                    _flameGame.handlePointerMove(details.localPosition),
                onPanEnd: (details) => _flameGame.handlePointerUp(
                  details.velocity.pixelsPerSecond,
                ),
                child: GameWidget(game: _flameGame),
              ),
            ),

            // 2. FLOATING HEADLINE PILL SYNCED TO THE FALLING DROPLET (during play — ZERO bottom buttons!)
            if (_phase == _GamePhase.playing && currentRound != null)
              ValueListenableBuilder<Offset?>(
                valueListenable: _flameGame.dropPositionNotifier,
                builder: (context, pos, _) {
                  if (pos == null) return const SizedBox.shrink();
                  final pillTop = (pos.dy - SizeConfig.h(120))
                      .clamp(topPad + SizeConfig.h(68), screenH * 0.58);
                  return Positioned(
                    top: pillTop,
                    left: SizeConfig.w(18),
                    right: SizeConfig.w(18),
                    child: IgnorePointer(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(SizeConfig.r(20)),
                        child: BackdropFilter(
                          filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
                          child: Container(
                            padding: EdgeInsets.symmetric(
                              horizontal: SizeConfig.w(15),
                              vertical: SizeConfig.h(10),
                            ),
                            decoration: BoxDecoration(
                              color: isLight
                                  ? Colors.white.withValues(alpha: 0.90)
                                  : isAmoled
                                      ? DailyDropColors.amoledSurface
                                          .withValues(alpha: 0.92)
                                      : const Color(0xFF0F1F3D)
                                          .withValues(alpha: 0.78),
                              borderRadius:
                                  BorderRadius.circular(SizeConfig.r(20)),
                              border: Border.all(
                                color: isLight
                                    ? const Color(0xFF0284C7)
                                        .withValues(alpha: 0.25)
                                    : const Color(0xFF38BDF8)
                                        .withValues(alpha: 0.36),
                              ),
                            ),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  'DROP ${_roundIdx + 1} / $totalRounds · ${currentRound.sourceTag}',
                                  style: GoogleFonts.plusJakartaSans(
                                    fontSize: SizeConfig.sp(9.5),
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 0.85,
                                    color: isLight
                                        ? const Color(0xFF0284C7)
                                        : const Color(0xFF7DD3FC),
                                  ),
                                ),
                                SizedBox(height: SizeConfig.h(4)),
                                Text(
                                  currentRound.claim,
                                  textAlign: TextAlign.center,
                                  style: GoogleFonts.plusJakartaSans(
                                    fontSize: SizeConfig.sp(13.8),
                                    fontWeight: FontWeight.w700,
                                    height: 1.3,
                                    color: isLight
                                        ? const Color(0xFF0F172A)
                                        : Colors.white,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),

            // 3. MINIMAL FLASH FEEDBACK TEXT (CAUGHT! / BUSTED! / THAT WAS REAL / THAT WAS A MYTH)
            if (_phase == _GamePhase.feedback)
              Positioned.fill(
                child: IgnorePointer(
                  child: Align(
                    alignment: const Alignment(0, -0.22),
                    child: Text(
                      _feedbackLabel,
                      textAlign: TextAlign.center,
                      style: AppFonts.display(
                        size: SizeConfig.sp(32),
                        weight: FontWeight.w900,
                        color: _feedbackColor,
                      ).copyWith(
                        shadows: [
                          Shadow(
                            color: _feedbackColor.withValues(alpha: 0.7),
                            blurRadius: 24,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),

            // 4. TOP HUD BAR + OVERLAYS (SafeArea protects notch & gesture bar while canvas stays edge-to-edge)
            SafeArea(
              child: Column(
                children: [
                  GameHudBar(
                    streak: gameState.stats.streak,
                    totalRounds: totalRounds,
                    results: _results,
                    activeRoundIdx: _roundIdx,
                    isPlaying: _phase == _GamePhase.playing,
                    rankName:
                        '${gameState.rankInfo.current.emoji} ${gameState.rankInfo.current.name}',
                    isMuted: _soundMuted,
                    onToggleMute: _toggleSoundMute,
                    onClose: () {
                      _audioEngine.stopMusic();
                      if (Navigator.of(context).canPop()) {
                        Navigator.of(context).pop();
                      } else {
                        context.go(RouteNames.home);
                      }
                    },
                  ),
                  Expanded(
                    child: gameState.isLoading && rounds.isEmpty
                        ? Center(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                GlossyTeardropIcon(
                                  size: SizeConfig.r(38),
                                  state: TeardropVisualState.active,
                                ),
                                SizeConfig.verticalSpacer(1.8),
                                Text(
                                  'Distilling today\'s news droplets...',
                                  style: GoogleFonts.plusJakartaSans(
                                    fontSize: SizeConfig.sp(13),
                                    fontWeight: FontWeight.w600,
                                    color: isLight
                                        ? const Color(0xFF0369A1)
                                        : const Color(0xFFBAE6FD),
                                  ),
                                ),
                              ],
                            ),
                          )
                        : rounds.isEmpty
                            ? Center(
                                child: Padding(
                                  padding: EdgeInsets.all(SizeConfig.r(24)),
                                  child: Text(
                                    'Today\'s droplets aren\'t ready yet. Check back once stories publish!',
                                    textAlign: TextAlign.center,
                                    style: GoogleFonts.plusJakartaSans(
                                      fontSize: SizeConfig.sp(13.5),
                                      color: isLight
                                          ? const Color(0xFF334155)
                                          : Colors.white.withValues(alpha: 0.8),
                                    ),
                                  ),
                                ),
                              )
                            : switch (_phase) {
                                _GamePhase.intro => GameIntroOverlay(
                                    gameState: gameState,
                                    onPlay: () => _startOrResumeRun(),
                                    onRestart: () =>
                                        _startOrResumeRun(forceFresh: true),
                                    onOpenTutorial: () {
                                      _flameGame.setPaused(true);
                                      setState(() => _showTutorial = true);
                                    },
                                  ),
                                _GamePhase.playing || _GamePhase.feedback =>
                                  const SizedBox.shrink(),
                                _GamePhase.summary => GameVictoryOverlay(
                                    gameState: gameState,
                                    results: _results,
                                    isPracticeReplay: _isPracticeReplay,
                                    onShareScore: _shareScorecard,
                                    onReplay: () =>
                                        _startOrResumeRun(forceFresh: true),
                                    onReadDrop: widget.onJumpToDrop,
                                  ),
                              },
                  ),
                ],
              ),
            ),

            // 5. INTERACTIVE GESTURE TUTORIAL OVERLAY
            if (_showTutorial)
              Positioned.fill(
                child: SafeArea(
                  child: GameTutorialOverlay(onDismiss: _dismissTutorial),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
