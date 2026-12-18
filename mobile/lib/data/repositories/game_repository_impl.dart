import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'package:daily_drop/core/config/env_config.dart';
import 'package:daily_drop/core/constants/storage_keys.dart';
import 'package:daily_drop/data/datasources/remote/supabase_remote_datasource.dart';
import 'package:daily_drop/domain/entities/game_entity.dart';
import 'package:daily_drop/domain/repositories/game_repository.dart';

class GameRepositoryImpl implements GameRepository {
  GameRepositoryImpl(this._remote, this._prefs);

  final SupabaseRemoteDataSource _remote;
  final SharedPreferences _prefs;

  @override
  SavedDayProgress? readSameDayProgress(String editionDate) {
    try {
      final raw = _prefs.getString(StorageKeys.gameSameDayProgress);
      if (raw == null || raw.isEmpty) return null;
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      final savedDate = decoded['editionDate']?.toString() ?? '';
      if (savedDate != editionDate) {
        _prefs.remove(StorageKeys.gameSameDayProgress);
        return null;
      }
      final roundIdx = (decoded['roundIdx'] as num?)?.toInt() ?? 0;
      final results = (decoded['results'] as List<dynamic>? ?? [])
          .map((v) => v == true)
          .toList();
      return SavedDayProgress(
        editionDate: savedDate,
        roundIdx: roundIdx,
        results: results,
      );
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> saveSameDayProgress(SavedDayProgress? progress) async {
    try {
      if (progress == null) {
        await _prefs.remove(StorageKeys.gameSameDayProgress);
        return;
      }
      await _prefs.setString(
        StorageKeys.gameSameDayProgress,
        jsonEncode({
          'editionDate': progress.editionDate,
          'roundIdx': progress.roundIdx,
          'results': progress.results,
        }),
      );
    } catch (_) {}
  }

  DailyGameStats _readLocalStats(String editionDate) {
    try {
      final raw = _prefs.getString(StorageKeys.gameHistory);
      if (raw == null || raw.isEmpty) return const DailyGameStats();
      final decoded = jsonDecode(raw) as List<dynamic>;
      final entries = decoded.whereType<Map<String, dynamic>>().toList();
      if (entries.isEmpty) return const DailyGameStats();

      Map<String, dynamic>? todayEntry;
      final dates = <String>[];
      final history = <ScoreHistoryItem>[];
      for (final e in entries) {
        final d = e['editionDate']?.toString() ?? '';
        if (d.isEmpty) continue;
        dates.add(d);
        history.add(
          ScoreHistoryItem(
            editionDate: d,
            score: (e['score'] as num?)?.toInt() ?? 0,
            totalRounds: (e['totalRounds'] as num?)?.toInt() ?? 6,
          ),
        );
        if (d == editionDate) todayEntry = e;
      }

      final net = DropGameEngine.calculateNetXpAndPenalty(history, editionDate);

      return DailyGameStats(
        streak: DropGameEngine.calculateStreak(dates, editionDate),
        totalXp: net.totalXp,
        missedDaysPenalty: net.missedDaysPenalty,
        gamesPlayed: entries.length,
        playedToday: todayEntry != null,
        todayScore: (todayEntry?['score'] as num?)?.toInt(),
        todayResults: (todayEntry?['results'] as List<dynamic>? ?? [])
            .map((v) => v == true)
            .toList(),
      );
    } catch (_) {
      return const DailyGameStats();
    }
  }

  Future<DailyGameStats> _saveLocalScore({
    required String editionDate,
    required int score,
    required int totalRounds,
    required int xpEarned,
    required List<bool> results,
  }) async {
    try {
      final raw = _prefs.getString(StorageKeys.gameHistory);
      final existing = raw != null && raw.isNotEmpty
          ? (jsonDecode(raw) as List<dynamic>)
              .whereType<Map<String, dynamic>>()
              .where((e) => e['editionDate']?.toString() != editionDate)
              .toList()
          : <Map<String, dynamic>>[];

      final next = [
        {
          'editionDate': editionDate,
          'score': score,
          'totalRounds': totalRounds,
          'xpEarned': xpEarned,
          'results': results,
        },
        ...existing,
      ].take(180).toList();

      await _prefs.setString(StorageKeys.gameHistory, jsonEncode(next));
    } catch (_) {}
    return _readLocalStats(editionDate);
  }

  Future<DailyGameStats?> _loadRemoteStats(
    String editionDate,
    String? profileId,
  ) async {
    if (profileId == null || profileId.isEmpty) return null;

    try {
      final rows = List<Map<String, dynamic>>.from(
        await _remote.client
            .from('game_scores')
            .select('edition_date, score, total_rounds, results')
            .eq('user_id', profileId)
            .order('edition_date', ascending: false)
            .limit(365) as List,
      );
      if (rows.isEmpty) return const DailyGameStats();

      Map<String, dynamic>? todayRow;
      final dates = <String>[];
      final history = <ScoreHistoryItem>[];
      for (final row in rows) {
        final d = row['edition_date']?.toString() ?? '';
        final shortDate = d.length >= 10 ? d.substring(0, 10) : d;
        if (shortDate.isEmpty) continue;
        dates.add(shortDate);
        history.add(
          ScoreHistoryItem(
            editionDate: shortDate,
            score: (row['score'] as num?)?.toInt() ?? 0,
            totalRounds: (row['total_rounds'] as num?)?.toInt() ?? 6,
          ),
        );
        if (shortDate == editionDate) todayRow = row;
      }

      final net = DropGameEngine.calculateNetXpAndPenalty(history, editionDate);

      return DailyGameStats(
        streak: DropGameEngine.calculateStreak(dates, editionDate),
        totalXp: net.totalXp,
        missedDaysPenalty: net.missedDaysPenalty,
        gamesPlayed: rows.length,
        playedToday: todayRow != null,
        todayScore: (todayRow?['score'] as num?)?.toInt(),
        todayResults: (todayRow?['results'] as List<dynamic>? ?? [])
            .map((v) => v == true)
            .toList(),
      );
    } catch (_) {
      return null;
    }
  }

  Future<List<LeaderboardEntry>> _loadLeaderboard(
    String editionDate,
    String? currentProfileId,
  ) async {
    try {
      final data = await _remote.client.rpc(
        'get_game_leaderboard',
        params: {'p_today': editionDate},
      );
      if (data is List) {
        return data
            .whereType<Map<String, dynamic>>()
            .map(
              (row) => LeaderboardEntry.fromJson(
                row,
                currentUserId: currentProfileId,
              ),
            )
            .toList();
      }
    } catch (_) {}
    return const [];
  }

  @override
  Future<DailyGameData> fetchTodayGame() async {
    final editionDate = DropGameEngine.todayIstDate();
    var title = 'Catch the Drop';
    var rounds = <GameRound>[];
    var fallbackLeaderboard = <LeaderboardEntry>[];

    // 1. Check cached daily game directly in Supabase
    try {
      final row = await _remote.client
          .from('daily_drop_games')
          .select('edition_date, title, rounds')
          .eq('edition_date', editionDate)
          .maybeSingle();

      if (row != null && row['rounds'] is List) {
        title = row['title']?.toString() ?? title;
        rounds = (row['rounds'] as List<dynamic>)
            .whereType<Map<String, dynamic>>()
            .map(GameRound.fromJson)
            .where((r) => r.claim.isNotEmpty)
            .toList();
      }
    } catch (_) {}

    // 2. If not cached yet, request Web API to generate & cache once for today
    if (rounds.isEmpty) {
      try {
        final uri = Uri.parse('${EnvConfig.webAppUrl}/api/game/today');
        final response =
            await http.get(uri).timeout(const Duration(seconds: 12));
        if (response.statusCode == 200) {
          final body = jsonDecode(response.body) as Map<String, dynamic>;
          title = body['title']?.toString() ?? title;
          rounds = (body['rounds'] as List<dynamic>? ?? [])
              .whereType<Map<String, dynamic>>()
              .map(GameRound.fromJson)
              .where((r) => r.claim.isNotEmpty)
              .toList();
          fallbackLeaderboard = (body['leaderboard'] as List<dynamic>? ?? [])
              .whereType<Map<String, dynamic>>()
              .map(LeaderboardEntry.fromJson)
              .toList();
        }
      } catch (_) {}
    }

    final profile = await _remote.getCurrentProfile();
    final localStats = _readLocalStats(editionDate);
    final results = await Future.wait<dynamic>([
      _loadRemoteStats(editionDate, profile?.id),
      _loadLeaderboard(editionDate, profile?.id),
    ]);

    final remoteStats = results[0] as DailyGameStats?;
    final rpcLeaderboard = results[1] as List<LeaderboardEntry>;
    final leaderboard =
        rpcLeaderboard.isNotEmpty ? rpcLeaderboard : fallbackLeaderboard;

    final stats = (remoteStats != null &&
            (remoteStats.gamesPlayed > 0 || localStats.gamesPlayed == 0))
        ? remoteStats
        : localStats;

    return DailyGameData(
      editionDate: editionDate,
      title: title,
      rounds: rounds,
      stats: stats,
      leaderboard: leaderboard,
    );
  }

  @override
  Future<GameSaveResult> saveRunScore({
    required String editionDate,
    required int score,
    required int totalRounds,
    required List<bool> results,
  }) async {
    final xpEarned = DropGameEngine.calculateRunXp(score, totalRounds);
    final local = await _saveLocalScore(
      editionDate: editionDate,
      score: score,
      totalRounds: totalRounds,
      xpEarned: xpEarned,
      results: results,
    );
    await saveSameDayProgress(null);

    final profile = await _remote.getCurrentProfile();
    if (profile != null) {
      try {
        await _remote.client.from('game_scores').upsert(
          {
            'user_id': profile.id,
            'edition_date': editionDate,
            'score': score,
            'total_rounds': totalRounds,
            'xp_earned': xpEarned,
            'results': results,
            'played_at': DateTime.now().toUtc().toIso8601String(),
          },
          onConflict: 'user_id,edition_date',
        );
        final fetched = await Future.wait<dynamic>([
          _loadRemoteStats(editionDate, profile.id),
          _loadLeaderboard(editionDate, profile.id),
        ]);
        final remote = fetched[0] as DailyGameStats?;
        final leaderboard = fetched[1] as List<LeaderboardEntry>;
        if (remote != null) {
          return GameSaveResult(stats: remote, leaderboard: leaderboard);
        }
      } catch (_) {}
    }

    final leaderboard = await _loadLeaderboard(editionDate, profile?.id);
    return GameSaveResult(stats: local, leaderboard: leaderboard);
  }
}
