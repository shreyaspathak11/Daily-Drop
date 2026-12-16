import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'package:daily_drop/core/config/env_config.dart';
import 'package:daily_drop/data/datasources/remote/supabase_remote_datasource.dart';
import 'package:daily_drop/domain/entities/game_entity.dart';
import 'package:daily_drop/domain/repositories/game_repository.dart';

const String _localHistoryKey = 'dd_catch_drop_history_v1';

class GameRepositoryImpl implements GameRepository {
  GameRepositoryImpl(this._remote, this._prefs);

  final SupabaseRemoteDataSource _remote;
  final SharedPreferences _prefs;

  DailyGameStats _readLocalStats(String editionDate) {
    try {
      final raw = _prefs.getString(_localHistoryKey);
      if (raw == null || raw.isEmpty) return const DailyGameStats();
      final decoded = jsonDecode(raw) as List<dynamic>;
      final entries = decoded.whereType<Map<String, dynamic>>().toList();
      if (entries.isEmpty) return const DailyGameStats();

      Map<String, dynamic>? todayEntry;
      var totalXp = 0;
      final dates = <String>[];
      for (final e in entries) {
        final d = e['editionDate']?.toString() ?? '';
        if (d.isNotEmpty) dates.add(d);
        totalXp += (e['xpEarned'] as num?)?.toInt() ?? 0;
        if (d == editionDate) todayEntry = e;
      }

      return DailyGameStats(
        streak: DropGameEngine.calculateStreak(dates, editionDate),
        totalXp: totalXp,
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
      final raw = _prefs.getString(_localHistoryKey);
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
      ].take(90).toList();

      await _prefs.setString(_localHistoryKey, jsonEncode(next));
    } catch (_) {}
    return _readLocalStats(editionDate);
  }

  Future<DailyGameStats?> _loadRemoteStats(String editionDate) async {
    final profile = await _remote.getCurrentProfile();
    if (profile == null) return null;

    try {
      final rows = List<Map<String, dynamic>>.from(
        await _remote.client
            .from('game_scores')
            .select('edition_date, score, total_rounds, xp_earned, results')
            .eq('user_id', profile.id)
            .order('edition_date', ascending: false)
            .limit(120) as List,
      );
      if (rows.isEmpty) return const DailyGameStats();

      Map<String, dynamic>? todayRow;
      var totalXp = 0;
      final dates = <String>[];
      for (final row in rows) {
        final d = (row['edition_date']?.toString() ?? '');
        final shortDate = d.length >= 10 ? d.substring(0, 10) : d;
        if (shortDate.isNotEmpty) dates.add(shortDate);
        totalXp += (row['xp_earned'] as num?)?.toInt() ?? 0;
        if (shortDate == editionDate) todayRow = row;
      }

      return DailyGameStats(
        streak: DropGameEngine.calculateStreak(dates, editionDate),
        totalXp: totalXp,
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

  @override
  Future<DailyGameData> fetchTodayGame() async {
    final editionDate = DropGameEngine.todayIstDate();
    var title = 'Catch the Drop';
    var rounds = <GameRound>[];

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
        }
      } catch (_) {}
    }

    final localStats = _readLocalStats(editionDate);
    final remoteStats = await _loadRemoteStats(editionDate);
    final stats =
        (remoteStats != null && remoteStats.totalXp >= localStats.totalXp)
            ? remoteStats
            : localStats;

    return DailyGameData(
      editionDate: editionDate,
      title: title,
      rounds: rounds,
      stats: stats,
    );
  }

  @override
  Future<DailyGameStats> saveRunScore({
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
        final remote = await _loadRemoteStats(editionDate);
        if (remote != null) return remote;
      } catch (_) {}
    }

    return local;
  }
}
