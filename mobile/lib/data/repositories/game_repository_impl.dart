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
            bonusXp: (e['bonusXp'] as num?)?.toInt() ?? 0,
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
        todayBonusXp: (todayEntry?['bonusXp'] as num?)?.toInt() ?? 0,
        completedQuests:
            (todayEntry?['completedQuests'] as List<dynamic>? ?? [])
                .map((v) => v.toString())
                .where(
                  (q) =>
                      DailyQuestIds.rewards.containsKey(q) ||
                      q.startsWith('storm_rush_xp:'),
                )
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
      final all = raw != null && raw.isNotEmpty
          ? (jsonDecode(raw) as List<dynamic>)
              .whereType<Map<String, dynamic>>()
              .toList()
          : <Map<String, dynamic>>[];
      Map<String, dynamic>? prevToday;
      for (final e in all) {
        if (e['editionDate']?.toString() == editionDate) {
          prevToday = e;
          break;
        }
      }
      final existing = all
          .where((e) => e['editionDate']?.toString() != editionDate)
          .toList();

      final next = [
        {
          'editionDate': editionDate,
          'score': score,
          'totalRounds': totalRounds,
          'xpEarned': xpEarned,
          'bonusXp': (prevToday?['bonusXp'] as num?)?.toInt() ?? 0,
          'completedQuests': prevToday?['completedQuests'] ?? const <String>[],
          'results': results,
        },
        ...existing,
      ].take(180).toList();

      await _prefs.setString(StorageKeys.gameHistory, jsonEncode(next));
    } catch (_) {}
    return _readLocalStats(editionDate);
  }

  Future<(DailyGameStats, int)> _saveLocalQuestClaim({
    required String editionDate,
    required String questId,
    int? rushScore,
  }) async {
    var newlyAwarded = 0;
    try {
      final raw = _prefs.getString(StorageKeys.gameHistory);
      final all = raw != null && raw.isNotEmpty
          ? (jsonDecode(raw) as List<dynamic>)
              .whereType<Map<String, dynamic>>()
              .toList()
          : <Map<String, dynamic>>[];
      Map<String, dynamic>? prevToday;
      for (final e in all) {
        if (e['editionDate']?.toString() == editionDate) {
          prevToday = e;
          break;
        }
      }
      final prevQuests = (prevToday?['completedQuests'] as List<dynamic>? ?? [])
          .map((v) => v.toString())
          .toList();

      List<String> nextQuests;
      if (questId == DailyQuestIds.stormRush) {
        final merged = DailyQuestIds.mergeStormRushScore(
          prevQuests,
          rushScore ?? DailyQuestIds.maxStormRushXp,
        );
        nextQuests = merged.nextQuests;
        newlyAwarded = merged.deltaAwarded;
      } else {
        final alreadyDone = prevQuests.contains(questId);
        nextQuests = alreadyDone ? prevQuests : [...prevQuests, questId];
        newlyAwarded = alreadyDone ? 0 : (DailyQuestIds.rewards[questId] ?? 0);
      }
      final nextBonus = DailyQuestIds.bonusXpFor(nextQuests);

      final updated = prevToday != null
          ? {
              ...prevToday,
              'bonusXp': nextBonus,
              'completedQuests': nextQuests,
            }
          : {
              'editionDate': editionDate,
              'score': 0,
              'totalRounds': 6,
              'xpEarned': 5,
              'bonusXp': nextBonus,
              'completedQuests': nextQuests,
              'results': const <bool>[],
            };
      final others = all
          .where((e) => e['editionDate']?.toString() != editionDate)
          .toList();
      await _prefs.setString(
        StorageKeys.gameHistory,
        jsonEncode([updated, ...others].take(180).toList()),
      );
    } catch (_) {}
    return (_readLocalStats(editionDate), newlyAwarded);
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
            .select(
              'edition_date, score, total_rounds, bonus_xp, completed_quests, results',
            )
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
            bonusXp: (row['bonus_xp'] as num?)?.toInt() ?? 0,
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
        todayBonusXp: (todayRow?['bonus_xp'] as num?)?.toInt() ?? 0,
        completedQuests:
            (todayRow?['completed_quests'] as List<dynamic>? ?? [])
                .map((v) => v.toString())
                .where(
                  (q) =>
                      DailyQuestIds.rewards.containsKey(q) ||
                      q.startsWith('storm_rush_xp:'),
                )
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

  List<GameRound> _buildRushRoundsFromDrops(
    List<Map<String, dynamic>> drops,
    Set<String> excludeIds,
    String seedKey,
  ) {
    final pool = drops
        .where((d) => !excludeIds.contains(d['id']?.toString() ?? ''))
        .toList();
    final source = pool.length >= 6 ? pool : drops;
    final rush = <GameRound>[];

    for (var i = 0; i < source.length && rush.length < 10; i++) {
      final drop = source[i];
      final id = drop['id']?.toString() ?? '';
      final title = drop['title']?.toString() ?? '';
      if (title.isEmpty) continue;
      final bullets = drop['summary_bullets'] as List<dynamic>? ?? const [];
      final firstBullet =
          bullets.isNotEmpty ? bullets.first.toString().trim() : title;
      final tags = drop['tags'] as List<dynamic>? ?? const [];
      final tag = tags.isNotEmpty
          ? tags.first.toString().toUpperCase().substring(
                0,
                tags.first.toString().length.clamp(0, 14),
              )
          : 'TECH';
      final words = title.split(' ');
      final shortTopic = words.take(5).join(' ');
      final trimmedTopic = shortTopic.length > 44
          ? shortTopic.substring(0, 44)
          : shortTopic;

      final makeMyth =
          rush.length % 3 == 1 || (i >= 6 && rush.length % 2 == 1);
      final seed =
          (seedKey.isNotEmpty ? seedKey.codeUnitAt(seedKey.length - 1) : 3) +
              i * 7;

      if (makeMyth) {
        final templates = [
          'Rumor: $tag canceled "$trimmedTopic" after regulators blocked all releases',
          'Claim: $tag is charging a mandatory \$500/month fee for "$trimmedTopic"',
          'Rumor: Engineers shut down "$trimmedTopic" permanently due to a fatal bug',
          'Claim: $tag replaced its team with an offline 1990s mainframe for "$trimmedTopic"',
        ];
        final claim = templates[seed % templates.length];
        rush.add(
          GameRound(
            id: 'rush_${rush.length + 1}',
            claim: claim.length > 102 ? claim.substring(0, 102) : claim,
            isReal: false,
            explanation:
                'False — real headline: ${title.length > 140 ? title.substring(0, 140) : title}',
            dropId: id,
            sourceTag: tag,
          ),
        );
      } else {
        rush.add(
          GameRound(
            id: 'rush_${rush.length + 1}',
            claim: title.length > 96 ? title.substring(0, 96) : title,
            isReal: true,
            explanation: firstBullet.length > 180
                ? firstBullet.substring(0, 180)
                : firstBullet,
            dropId: id,
            sourceTag: tag,
          ),
        );
      }
    }
    return rush;
  }

  @override
  Future<DailyGameData> fetchTodayGame() async {
    final editionDate = DropGameEngine.todayIstDate();
    var title = 'Catch the Drop';
    var rounds = <GameRound>[];
    var rushRounds = <GameRound>[];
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
          rushRounds = (body['rush_rounds'] as List<dynamic>? ?? [])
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

    // 3. Build 10 fast Storm Rush rounds from recent published stories
    if (rushRounds.isEmpty) {
      try {
        final archive = List<Map<String, dynamic>>.from(
          await _remote.client
              .from('drops')
              .select('id, title, tags, summary_bullets')
              .eq('status', 'published')
              .order('published_at', ascending: false)
              .limit(24) as List,
        );
        if (archive.isNotEmpty) {
          final mainIds = rounds
              .map((r) => r.dropId)
              .whereType<String>()
              .toSet();
          rushRounds = _buildRushRoundsFromDrops(archive, mainIds, editionDate);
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
      rushRounds: rushRounds.isNotEmpty ? rushRounds : rounds,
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
        final existing = await _remote.client
            .from('game_scores')
            .select('bonus_xp, completed_quests')
            .eq('user_id', profile.id)
            .eq('edition_date', editionDate)
            .maybeSingle();

        await _remote.client.from('game_scores').upsert(
          {
            'user_id': profile.id,
            'edition_date': editionDate,
            'score': score,
            'total_rounds': totalRounds,
            'xp_earned': xpEarned,
            'bonus_xp': (existing?['bonus_xp'] as num?)?.toInt() ?? 0,
            'completed_quests':
                existing?['completed_quests'] ?? const <String>[],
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

  @override
  Future<GameSaveResult> claimQuest({
    required String editionDate,
    required String questId,
    int? rushScore,
  }) async {
    if (!DailyQuestIds.rewards.containsKey(questId)) {
      return GameSaveResult(
        stats: _readLocalStats(editionDate),
        leaderboard: const [],
      );
    }

    final (localStats, localAwarded) = await _saveLocalQuestClaim(
      editionDate: editionDate,
      questId: questId,
      rushScore: rushScore,
    );

    final profile = await _remote.getCurrentProfile();
    if (profile != null) {
      try {
        final existing = await _remote.client
            .from('game_scores')
            .select('score, total_rounds, xp_earned, results, completed_quests')
            .eq('user_id', profile.id)
            .eq('edition_date', editionDate)
            .maybeSingle();

        final prevQuests =
            (existing?['completed_quests'] as List<dynamic>? ?? [])
                .map((v) => v.toString())
                .toList();

        List<String> nextQuests;
        int awarded;
        if (questId == DailyQuestIds.stormRush) {
          final merged = DailyQuestIds.mergeStormRushScore(
            prevQuests,
            rushScore ?? DailyQuestIds.maxStormRushXp,
          );
          nextQuests = merged.nextQuests;
          awarded = merged.deltaAwarded;
        } else {
          final alreadyDone = prevQuests.contains(questId);
          nextQuests = alreadyDone ? prevQuests : [...prevQuests, questId];
          awarded = alreadyDone ? 0 : (DailyQuestIds.rewards[questId] ?? 0);
        }
        final nextBonus = DailyQuestIds.bonusXpFor(nextQuests);

        if (existing != null) {
          await _remote.client
              .from('game_scores')
              .update({
                'bonus_xp': nextBonus,
                'completed_quests': nextQuests,
              })
              .eq('user_id', profile.id)
              .eq('edition_date', editionDate);
        } else {
          await _remote.client.from('game_scores').insert({
            'user_id': profile.id,
            'edition_date': editionDate,
            'score': 0,
            'total_rounds': 6,
            'xp_earned': 5,
            'bonus_xp': nextBonus,
            'completed_quests': nextQuests,
            'results': const <bool>[],
            'played_at': DateTime.now().toUtc().toIso8601String(),
          });
        }

        final fetched = await Future.wait<dynamic>([
          _loadRemoteStats(editionDate, profile.id),
          _loadLeaderboard(editionDate, profile.id),
        ]);
        final remote = fetched[0] as DailyGameStats?;
        final leaderboard = fetched[1] as List<LeaderboardEntry>;
        if (remote != null) {
          return GameSaveResult(
            stats: remote,
            leaderboard: leaderboard,
            bonusAwarded: awarded,
          );
        }
      } catch (_) {}
    }

    final leaderboard = await _loadLeaderboard(editionDate, profile?.id);
    return GameSaveResult(
      stats: localStats,
      leaderboard: leaderboard,
      bonusAwarded: localAwarded,
    );
  }
}
