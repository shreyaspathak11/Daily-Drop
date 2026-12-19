import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:daily_drop/data/providers/app_providers.dart';
import 'package:daily_drop/domain/entities/game_entity.dart';
import 'package:daily_drop/domain/repositories/game_repository.dart';

class DailyGameState {
  const DailyGameState({
    required this.editionDate,
    this.title = 'Catch the Drop',
    this.rounds = const [],
    this.rushRounds = const [],
    this.stats = const DailyGameStats(),
    this.leaderboard = const [],
    this.savedProgress,
    this.isLoading = false,
    this.hasLoaded = false,
    this.lastFetchedAt,
  });

  final String editionDate;
  final String title;
  final List<GameRound> rounds;
  final List<GameRound> rushRounds;
  final DailyGameStats stats;
  final List<LeaderboardEntry> leaderboard;
  final SavedDayProgress? savedProgress;
  final bool isLoading;
  final bool hasLoaded;
  final DateTime? lastFetchedAt;

  DropRankProgress get rankInfo => DropGameEngine.getRank(stats.totalXp);

  bool get canResume =>
      !stats.playedToday &&
      savedProgress != null &&
      savedProgress!.editionDate == editionDate &&
      savedProgress!.roundIdx > 0 &&
      savedProgress!.roundIdx < rounds.length;

  DailyGameState copyWith({
    String? editionDate,
    String? title,
    List<GameRound>? rounds,
    List<GameRound>? rushRounds,
    DailyGameStats? stats,
    List<LeaderboardEntry>? leaderboard,
    SavedDayProgress? savedProgress,
    bool clearSavedProgress = false,
    bool? isLoading,
    bool? hasLoaded,
    DateTime? lastFetchedAt,
  }) {
    return DailyGameState(
      editionDate: editionDate ?? this.editionDate,
      title: title ?? this.title,
      rounds: rounds ?? this.rounds,
      rushRounds: rushRounds ?? this.rushRounds,
      stats: stats ?? this.stats,
      leaderboard: leaderboard ?? this.leaderboard,
      savedProgress:
          clearSavedProgress ? null : (savedProgress ?? this.savedProgress),
      isLoading: isLoading ?? this.isLoading,
      hasLoaded: hasLoaded ?? this.hasLoaded,
      lastFetchedAt: lastFetchedAt ?? this.lastFetchedAt,
    );
  }
}

class GameController extends StateNotifier<DailyGameState> {
  GameController(this._repo)
      : super(DailyGameState(editionDate: DropGameEngine.todayIstDate()));

  final GameRepository _repo;
  static const Duration _staleDuration = Duration(minutes: 3);
  bool _inFlight = false;

  Future<void> loadIfNeeded({bool force = false}) async {
    if (_inFlight) return;
    final today = DropGameEngine.todayIstDate();
    final dayChanged = state.editionDate != today;
    final last = state.lastFetchedAt;
    final isFresh = !dayChanged &&
        state.hasLoaded &&
        state.rounds.isNotEmpty &&
        last != null &&
        DateTime.now().difference(last) < _staleDuration;

    if (!force && isFresh) return;

    _inFlight = true;
    // Only show loading indicator when no cached rounds exist yet (or day rolled over)
    if (!state.hasLoaded || state.rounds.isEmpty || dayChanged) {
      state = state.copyWith(
        editionDate: today,
        clearSavedProgress: dayChanged,
        isLoading: true,
      );
    }

    try {
      final data = await _repo
          .fetchTodayGame()
          .timeout(const Duration(seconds: 14));
      final saved = data.stats.playedToday
          ? null
          : _repo.readSameDayProgress(data.editionDate);
      final validSaved = saved != null &&
              saved.roundIdx > 0 &&
              saved.roundIdx < data.rounds.length
          ? saved
          : null;

      state = state.copyWith(
        editionDate: data.editionDate,
        title: data.title,
        rounds: data.rounds,
        rushRounds: data.rushRounds,
        stats: data.stats,
        leaderboard: data.leaderboard,
        savedProgress: validSaved,
        clearSavedProgress: validSaved == null,
        isLoading: false,
        hasLoaded: true,
        lastFetchedAt: DateTime.now(),
      );
    } catch (_) {
      state = state.copyWith(isLoading: false, hasLoaded: true);
    } finally {
      _inFlight = false;
    }
  }

  Future<void> recordMidGameProgress({
    required int nextRoundIdx,
    required List<bool> results,
  }) async {
    final progress = SavedDayProgress(
      editionDate: state.editionDate,
      roundIdx: nextRoundIdx,
      results: List<bool>.from(results),
    );
    state = state.copyWith(savedProgress: progress);
    await _repo.saveSameDayProgress(progress);
  }

  Future<void> clearMidGameProgress() async {
    state = state.copyWith(clearSavedProgress: true);
    await _repo.saveSameDayProgress(null);
  }

  Future<void> completeRun({
    required int score,
    required int totalRounds,
    required List<bool> results,
  }) async {
    state = state.copyWith(clearSavedProgress: true);
    final saveResult = await _repo.saveRunScore(
      editionDate: state.editionDate,
      score: score,
      totalRounds: totalRounds,
      results: results,
    );
    state = state.copyWith(
      stats: saveResult.stats,
      leaderboard: saveResult.leaderboard.isNotEmpty
          ? saveResult.leaderboard
          : state.leaderboard,
      clearSavedProgress: true,
      lastFetchedAt: DateTime.now(),
    );
  }

  Future<int> claimQuest(String questId, {int? rushScore}) async {
    final result = await _repo.claimQuest(
      editionDate: state.editionDate,
      questId: questId,
      rushScore: rushScore,
    );
    state = state.copyWith(
      stats: result.stats,
      leaderboard:
          result.leaderboard.isNotEmpty ? result.leaderboard : state.leaderboard,
      lastFetchedAt: DateTime.now(),
    );
    return result.bonusAwarded;
  }
}

final dailyGameProvider =
    StateNotifierProvider<GameController, DailyGameState>((ref) {
  return GameController(ref.watch(gameRepositoryProvider));
});
