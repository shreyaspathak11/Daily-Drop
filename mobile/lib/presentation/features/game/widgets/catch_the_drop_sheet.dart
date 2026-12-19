import 'dart:async';
import 'dart:convert';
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
import 'package:daily_drop/presentation/features/game/audio/game_haptics.dart';
import 'package:daily_drop/presentation/features/game/controller/game_controller.dart';
import 'package:daily_drop/presentation/features/game/engine/catch_the_drop_flame_game.dart';
import 'package:daily_drop/presentation/features/game/widgets/game_arcade_painters.dart';
import 'package:daily_drop/presentation/features/game/widgets/game_hud_bar.dart';
import 'package:daily_drop/presentation/features/game/widgets/game_intro_overlay.dart';
import 'package:daily_drop/presentation/features/game/widgets/game_tutorial_overlay.dart';
import 'package:daily_drop/presentation/features/game/widgets/game_victory_overlay.dart';
import 'package:daily_drop/presentation/features/game/widgets/storm_avatar.dart';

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

  static const int _stormRushMaxLives = 3;

  int _roundIdx = 0;
  List<bool> _results = [];
  bool _isRushMode = false;
  int _rushLives = _stormRushMaxLives;
  List<bool> _rushResults = [];
  StormRushOutcome? _rushOutcome;
  int _readsToday = 0;
  String _feedbackLabel = '';
  Color _feedbackColor = const Color(0xFF67E8F9);
  Timer? _autoAdvanceTimer;

  int? _xpRollFrom;
  int? _myRankDelta;
  bool _isNewRank = false;
  DropRankTier? _evolvedFromRank;
  DropRankTier? _evolvedToRank;
  int _evolvedNewXp = 0;
  DropRankTier? _previewRank;

  @override
  void initState() {
    super.initState();
    _soundMuted =
        ref.read(sharedPrefsProvider).getBool(StorageKeys.gameSoundMuted) ==
            true;
    _audioEngine = CatchTheDropAudioEngine(initialMuted: _soundMuted);
    _flameGame = CatchTheDropFlameGame(
      onRoundResolved: _handleFlameOutcome,
      onDropGrab: () => GameHaptics.grab(),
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
    _readsToday = _readTodayStoryReads(gameState.editionDate).length;
    final total = gameState.rounds.length;

    if (gameState.stats.playedToday && gameState.stats.todayResults.isNotEmpty) {
      _results = List<bool>.from(gameState.stats.todayResults);
      _phase = _GamePhase.summary;
      final score = _results.where((ok) => ok).length;
      final isFull = total > 0 && score >= total;
      _flameGame.setIdleMode(
        fillRatio: isFull ? 0.96 : 0.34 + (score / total) * 0.56,
      );
      _flameGame.setFullGlassOverflow(isFull);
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

  List<String> _readTodayStoryReads(String editionDate) {
    try {
      final raw = ref.read(sharedPrefsProvider).getString(
            StorageKeys.gameStoryReads,
          );
      if (raw == null || raw.isEmpty) return const [];
      final parsed = jsonDecode(raw) as Map<String, dynamic>;
      if (parsed['editionDate']?.toString() != editionDate) return const [];
      return (parsed['ids'] as List<dynamic>? ?? const [])
          .map((v) => v.toString())
          .toList();
    } catch (_) {
      return const [];
    }
  }

  Future<List<String>> _recordTodayStoryRead(
    String editionDate,
    String dropId,
  ) async {
    final prev = _readTodayStoryReads(editionDate);
    final next = prev.contains(dropId) ? prev : [...prev, dropId];
    try {
      await ref.read(sharedPrefsProvider).setString(
            StorageKeys.gameStoryReads,
            jsonEncode({'editionDate': editionDate, 'ids': next}),
          );
    } catch (_) {}
    return next;
  }

  Future<int> _claimQuestBonus(String questId, {int? rushScore}) async {
    final beforeState = ref.read(dailyGameProvider);
    final preXp = beforeState.stats.totalXp;
    final preRank = DropGameEngine.getRank(preXp).current;

    final awarded = await ref
        .read(dailyGameProvider.notifier)
        .claimQuest(questId, rushScore: rushScore);
    if (!mounted) return awarded;

    final updated = ref.read(dailyGameProvider);
    _computeLeaderboardMovement(updated.leaderboard);
    final postXp = updated.stats.totalXp;
    if (postXp > preXp) {
      setState(() => _xpRollFrom = preXp);
      final postRank = DropGameEngine.getRank(postXp).current;
      if (postRank.minXp > preRank.minXp) {
        setState(() {
          _evolvedFromRank = preRank;
          _evolvedToRank = postRank;
          _evolvedNewXp = postXp;
        });
        _audioEngine.playEvolution();
        GameHaptics.evolve();
      }
    }
    return awarded;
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
      _isRushMode = false;
      _rushOutcome = null;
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
      _xpRollFrom = null;
      _evolvedFromRank = null;
      _evolvedToRank = null;
    });

    final total = gameState.rounds.isEmpty ? 6 : gameState.rounds.length;
    final correctSoFar = _results.where((ok) => ok).length;
    _flameGame.setFullGlassOverflow(false);
    _flameGame.setFillRatio(0.20 + (correctSoFar / total) * 0.72);
    _flameGame.setPaused(!tutorialSeen);
    _flameGame.spawnDrop(durationSeconds: _durationForRound(_roundIdx));
    if (tutorialSeen) {
      _audioEngine.startMusic();
      _audioEngine.playSpawn();
    }
  }

  void _startStormRush() {
    MotionCurves.impactLight();
    _autoAdvanceTimer?.cancel();
    final gameState = ref.read(dailyGameProvider);
    final rushPool = gameState.rushRounds.isNotEmpty
        ? gameState.rushRounds
        : gameState.rounds;
    if (rushPool.isEmpty) return;

    setState(() {
      _isRushMode = true;
      _rushLives = _stormRushMaxLives;
      _rushResults = [];
      _rushOutcome = null;
      _roundIdx = 0;
      _showTutorial = false;
      _evolvedFromRank = null;
      _evolvedToRank = null;
      _phase = _GamePhase.playing;
    });

    _flameGame.setFullGlassOverflow(false);
    _flameGame.setFillRatio(0.20);
    _flameGame.setPaused(false);
    _flameGame.spawnDrop(durationSeconds: _durationForRound(0, isRush: true));
    _audioEngine.startMusic();
    _audioEngine.playSpawn();
  }

  double _durationForRound(int index, {bool isRush = false}) {
    if (isRush) {
      return (4.6 - index * 0.14).clamp(3.2, 4.6);
    }
    return (6.0 - index * 0.24).clamp(4.7, 6.0);
  }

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
    final activeRounds = _isRushMode
        ? (gameState.rushRounds.isNotEmpty
            ? gameState.rushRounds
            : gameState.rounds)
        : gameState.rounds;
    if (_roundIdx >= activeRounds.length) return;
    final round = activeRounds[_roundIdx];

    final bool correct = switch (outcome) {
      DropActionOutcome.caught => round.isReal,
      DropActionOutcome.burst => !round.isReal,
      DropActionOutcome.missed => false,
    };

    if (outcome == DropActionOutcome.caught) {
      _audioEngine.playCatch(correct);
      GameHaptics.catchDrop(correct: correct);
    } else if (outcome == DropActionOutcome.burst) {
      _audioEngine.playBurst(correct);
      GameHaptics.burstDrop(correct: correct);
    } else {
      _audioEngine.playMiss();
      GameHaptics.miss();
    }

    final nextResults = [...(_isRushMode ? _rushResults : _results), correct];
    final total = activeRounds.length;
    final correctCount = nextResults.where((ok) => ok).length;
    final nextLives = _isRushMode
        ? (_rushLives - (correct ? 0 : 1)).clamp(0, _stormRushMaxLives)
        : _rushLives;

    // Update fixed crystal glass water fill smoothly on caught real drops
    _flameGame.setFillRatio(0.20 + (correctCount / total) * 0.72);

    // Save same-day mid-game progress for instant resume later today (daily mode only)
    if (!_isRushMode && !_isPracticeReplay && _roundIdx + 1 < total) {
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
      if (_isRushMode) {
        _rushResults = nextResults;
        _rushLives = nextLives;
      } else {
        _results = nextResults;
      }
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

  Future<void> _finishStormRush({required bool won}) async {
    final gameState = ref.read(dailyGameProvider);
    final rushPool = gameState.rushRounds.isNotEmpty
        ? gameState.rushRounds
        : gameState.rounds;
    final total = rushPool.isEmpty ? _rushResults.length : rushPool.length;
    final correctCount = _rushResults.where((ok) => ok).length;

    setState(() {
      _isRushMode = false;
      _phase = _GamePhase.summary;
    });
    _audioEngine.stopMusic();

    if (won || correctCount > 0) {
      final isPerfect = total > 0 && correctCount >= total;
      _audioEngine.playVictory(isPerfect: isPerfect);
      GameHaptics.victory(isPerfect: isPerfect);
      _flameGame.setIdleMode(
        fillRatio:
            (0.25 + (correctCount / (total == 0 ? 1 : total)) * 0.71).clamp(
          0.35,
          0.96,
        ),
      );
      _flameGame.setFullGlassOverflow(isPerfect);
      final awarded = await _claimQuestBonus(
        DailyQuestIds.stormRush,
        rushScore: correctCount,
      );
      if (mounted) {
        setState(() {
          _rushOutcome = StormRushOutcome(
            won: won || isPerfect,
            survived: correctCount,
            total: total,
            bonusXp: awarded,
          );
        });
      }
    } else {
      _audioEngine.playMiss();
      GameHaptics.miss();
      _flameGame.setIdleMode(fillRatio: 0.35);
      _flameGame.setFullGlassOverflow(false);
      setState(() {
        _rushOutcome = StormRushOutcome(
          won: false,
          survived: 0,
          total: total,
          bonusXp: 0,
        );
      });
    }
  }

  Future<void> _advanceToNextDrop() async {
    final gameState = ref.read(dailyGameProvider);
    final nextIdx = _roundIdx + 1;

    if (_isRushMode) {
      final rushPool = gameState.rushRounds.isNotEmpty
          ? gameState.rushRounds
          : gameState.rounds;
      if (_rushLives <= 0) {
        await _finishStormRush(won: false);
        return;
      }
      if (nextIdx >= rushPool.length) {
        await _finishStormRush(won: true);
        return;
      }
      setState(() {
        _roundIdx = nextIdx;
        _phase = _GamePhase.playing;
      });
      _flameGame.setPaused(false);
      _flameGame.spawnDrop(
        durationSeconds: _durationForRound(nextIdx, isRush: true),
      );
      _audioEngine.playSpawn();
      return;
    }

    if (nextIdx >= gameState.rounds.length) {
      final score = _results.where((ok) => ok).length;
      final total =
          gameState.rounds.isEmpty ? _results.length : gameState.rounds.length;
      final isFullGlass = total > 0 && score >= total;
      final preRunXp = gameState.stats.totalXp;
      final preRank = DropGameEngine.getRank(preRunXp).current;

      setState(() {
        _xpRollFrom = preRunXp;
        _phase = _GamePhase.summary;
      });
      _audioEngine.stopMusic();
      _audioEngine.playVictory(isPerfect: isFullGlass);
      GameHaptics.victory(isPerfect: isFullGlass);
      _flameGame.setIdleMode(
        fillRatio: isFullGlass
            ? 0.96
            : (0.32 + (score / total) * 0.58).clamp(0.32, 0.90),
      );
      _flameGame.setFullGlassOverflow(isFullGlass);

      if (!_isPracticeReplay) {
        await ref.read(dailyGameProvider.notifier).completeRun(
              score: score,
              totalRounds: total,
              results: _results,
            );
        if (!mounted) return;
        final updated = ref.read(dailyGameProvider);
        _computeLeaderboardMovement(updated.leaderboard);

        final postXp = updated.stats.totalXp;
        final postRank = DropGameEngine.getRank(postXp).current;
        if (postRank.minXp > preRank.minXp) {
          setState(() {
            _evolvedFromRank = preRank;
            _evolvedToRank = postRank;
            _evolvedNewXp = postXp;
          });
          _audioEngine.playEvolution();
          GameHaptics.evolve();
        }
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

  void _computeLeaderboardMovement(List<LeaderboardEntry> entries) {
    final myIdx = entries.indexWhere((e) => e.isMe);
    if (myIdx < 0) return;
    final currentRank = myIdx + 1;
    final prefs = ref.read(sharedPrefsProvider);
    final prevRank = prefs.getInt(StorageKeys.gamePrevRank);
    prefs.setInt(StorageKeys.gamePrevRank, currentRank);

    if (prevRank == null) {
      setState(() {
        _myRankDelta = null;
        _isNewRank = true;
      });
      return;
    }
    final delta = prevRank - currentRank;
    setState(() {
      _myRankDelta = delta;
      _isNewRank = false;
    });
    if (delta > 0) {
      GameHaptics.rankClimb();
    }
  }

  void _openRankPreview(DropRankTier tier) {
    _audioEngine.playAvatarPreview();
    GameHaptics.wheelTick();
    setState(() => _previewRank = tier);
  }

  Future<void> _handleReadDropFromWheel(String dropId) async {
    final gameState = ref.read(dailyGameProvider);
    final updatedReads =
        await _recordTodayStoryRead(gameState.editionDate, dropId);
    if (mounted) {
      setState(() => _readsToday = updatedReads.length);
    }
    if (updatedReads.length >= 2 &&
        !gameState.stats.completedQuests.contains(DailyQuestIds.read2)) {
      await _claimQuestBonus(DailyQuestIds.read2);
    }
    widget.onJumpToDrop?.call(dropId);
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
    if (!gameState.stats.completedQuests.contains(DailyQuestIds.shareScore)) {
      await _claimQuestBonus(DailyQuestIds.shareScore);
    }
  }

  @override
  Widget build(BuildContext context) {
    final gameState = ref.watch(dailyGameProvider);
    final authAsync = ref.watch(authStateProvider);
    final signedInUser = authAsync.valueOrNull?.session?.user ??
        ref.read(supabaseClientProvider).auth.currentUser;
    final isSignedIn = signedInUser != null;
    final themeMode = ref.watch(preferencesProvider.select((p) => p.theme));
    final isLight = themeMode == AppThemeMode.light;
    final isAmoled = themeMode == AppThemeMode.amoled;
    _flameGame.setThemeMode(themeMode);

    final rounds = gameState.rounds;
    final activeRounds = _isRushMode
        ? (gameState.rushRounds.isNotEmpty ? gameState.rushRounds : rounds)
        : rounds;
    final activeResults = _isRushMode ? _rushResults : _results;
    final totalRounds = activeRounds.isEmpty
        ? (_isRushMode ? 10 : 6)
        : activeRounds.length;
    final currentRound = (_roundIdx >= 0 && _roundIdx < activeRounds.length)
        ? activeRounds[_roundIdx]
        : null;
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
                            child: Text(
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
                    results: activeResults,
                    activeRoundIdx: _roundIdx,
                    isPlaying: _phase == _GamePhase.playing,
                    rankName: gameState.rankInfo.current.name,
                    rankId: gameState.rankInfo.current.id,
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
                  if ((_phase == _GamePhase.playing ||
                          _phase == _GamePhase.feedback) &&
                      _isRushMode)
                    Padding(
                      padding: EdgeInsets.only(top: SizeConfig.h(4)),
                      child: Container(
                        padding: EdgeInsets.symmetric(
                          horizontal: SizeConfig.w(11),
                          vertical: SizeConfig.h(3.5),
                        ),
                        decoration: BoxDecoration(
                          color: isLight
                              ? const Color(0xFFFFFBEB)
                              : const Color(0xFFF59E0B).withValues(alpha: 0.22),
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: const Color(0xFFFBBF24)
                                .withValues(alpha: 0.55),
                          ),
                        ),
                        child: Text(
                          '⚡  ${'❤️' * _rushLives}${'🖤' * (_stormRushMaxLives - _rushLives).clamp(0, _stormRushMaxLives)}  ${activeResults.length}/$totalRounds',
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: SizeConfig.sp(10.2),
                            fontWeight: FontWeight.w800,
                            color: isLight
                                ? const Color(0xFFB45309)
                                : const Color(0xFFFDE68A),
                          ),
                        ),
                      ),
                    ),
                  Expanded(
                    child: !isSignedIn
                        ? Padding(
                            padding: EdgeInsets.fromLTRB(
                              SizeConfig.w(20),
                              SizeConfig.h(12),
                              SizeConfig.w(20),
                              SizeConfig.h(145),
                            ),
                            child: Center(
                              child: GameFrostedCard(
                                padding: EdgeInsets.all(SizeConfig.r(22)),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    StormAvatar(
                                      rankId: 'dewdrop',
                                      size: SizeConfig.r(92),
                                      animate: true,
                                      showAura: true,
                                    ),
                                    SizeConfig.verticalSpacer(1.4),
                                    Text(
                                      'Catch the Drop',
                                      style: AppFonts.display(
                                        size: SizeConfig.sp(23),
                                        weight: FontWeight.w900,
                                        color: isLight
                                            ? const Color(0xFF0F172A)
                                            : Colors.white,
                                      ),
                                    ),
                                    SizeConfig.verticalSpacer(0.5),
                                    Text(
                                      'Sign in to play, track streaks & climb the Top 10.',
                                      textAlign: TextAlign.center,
                                      style: GoogleFonts.plusJakartaSans(
                                        fontSize: SizeConfig.sp(12),
                                        color: isLight
                                            ? const Color(0xFF475569)
                                            : Colors.white
                                                .withValues(alpha: 0.75),
                                      ),
                                    ),
                                    SizeConfig.verticalSpacer(1.8),
                                    SizedBox(
                                      width: double.infinity,
                                      child: GestureDetector(
                                        onTap: () {
                                          _audioEngine.stopMusic();
                                          Navigator.of(context).pop();
                                          context.push(RouteNames.login);
                                        },
                                        child: Container(
                                          padding: EdgeInsets.symmetric(
                                            vertical: SizeConfig.h(13),
                                          ),
                                          decoration: BoxDecoration(
                                            gradient: const LinearGradient(
                                              colors: [
                                                Color(0xFF34D399),
                                                Color(0xFF0EA5E9),
                                              ],
                                            ),
                                            borderRadius:
                                                BorderRadius.circular(999),
                                          ),
                                          alignment: Alignment.center,
                                          child: Text(
                                            'Sign In to Play',
                                            style: GoogleFonts.plusJakartaSans(
                                              fontSize: SizeConfig.sp(14),
                                              fontWeight: FontWeight.w800,
                                              color: const Color(0xFF04121F),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          )
                        : gameState.isLoading && rounds.isEmpty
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
                                    onPreviewRank: _openRankPreview,
                                  ),
                                _GamePhase.playing || _GamePhase.feedback =>
                                  const SizedBox.shrink(),
                                _GamePhase.summary => GameVictoryOverlay(
                                    gameState: gameState,
                                    results: _results,
                                    isPracticeReplay: _isPracticeReplay,
                                    readsToday: _readsToday,
                                    rushOutcome: _rushOutcome,
                                    xpRollFrom: _xpRollFrom,
                                    myRankDelta: _myRankDelta,
                                    isNewRank: _isNewRank,
                                    onShareScore: _shareScorecard,
                                    onReplay: () =>
                                        _startOrResumeRun(forceFresh: true),
                                    onStartStormRush: _startStormRush,
                                    onWheelTick: () {
                                      _audioEngine.playWheelTick();
                                      GameHaptics.wheelTick();
                                    },
                                    onXpTick: (step, totalSteps) {
                                      _audioEngine.playXpTick(step, totalSteps);
                                      GameHaptics.wheelTick();
                                    },
                                    onXpComplete: () =>
                                        _audioEngine.playXpComplete(),
                                    onPreviewRank: _openRankPreview,
                                    onReadDrop: _handleReadDropFromWheel,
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

            // 6. STORM AVATAR PREVIEW MODAL (Clicking Dewdrop / Rainmaker / Hailstorm / Cloudburst / Hurricane)
            if (_previewRank != null)
              Positioned.fill(
                child: StormAvatarPreviewModal(
                  selectedRank: _previewRank!,
                  playerXp: gameState.stats.totalXp,
                  onSelectRank: _openRankPreview,
                  onClose: () => setState(() => _previewRank = null),
                ),
              ),

            // 7. STORM AVATAR EVOLUTION CEREMONY OVERLAY
            if (_evolvedFromRank != null && _evolvedToRank != null)
              Positioned.fill(
                child: StormEvolutionOverlay(
                  fromRank: _evolvedFromRank!,
                  toRank: _evolvedToRank!,
                  newXp: _evolvedNewXp,
                  onDismiss: () {
                    setState(() {
                      _evolvedFromRank = null;
                      _evolvedToRank = null;
                    });
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }
}
