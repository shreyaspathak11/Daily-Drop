class GameRound {
  const GameRound({
    required this.id,
    required this.claim,
    required this.isReal,
    required this.explanation,
    this.dropId,
    this.sourceTag = 'TECH',
  });

  final String id;
  final String claim;
  final bool isReal;
  final String explanation;
  final String? dropId;
  final String sourceTag;

  factory GameRound.fromJson(Map<String, dynamic> json) {
    return GameRound(
      id: json['id']?.toString() ?? 'r',
      claim: json['claim']?.toString() ?? '',
      isReal: json['is_real'] == true,
      explanation: json['explanation']?.toString() ?? '',
      dropId: json['drop_id']?.toString(),
      sourceTag: (json['source_tag']?.toString() ?? 'TECH').toUpperCase(),
    );
  }
}

class DailyQuestIds {
  DailyQuestIds._();

  static const String stormRush = 'storm_rush';
  static const String read2 = 'read_2';
  static const String shareScore = 'share_score';

  static const Map<String, int> rewards = {
    stormRush: 10,
    read2: 3,
    shareScore: 2,
  };

  static const int maxStormRushXp = 10;
  static const int maxDailyBonusXp = 15;

  static int extractStormRushBestXp(List<String> completedQuests) {
    var best = 0;
    for (final q in completedQuests) {
      if (q == stormRush) {
        best = maxStormRushXp;
      } else if (q.startsWith('storm_rush_xp:')) {
        final parsed = int.tryParse(q.substring('storm_rush_xp:'.length));
        if (parsed != null) {
          final clamped = parsed.clamp(0, maxStormRushXp);
          if (clamped > best) best = clamped;
        }
      }
    }
    return best;
  }

  static ({List<String> nextQuests, int bestRushXp, int deltaAwarded})
      mergeStormRushScore(List<String> prevQuests, int newScore) {
    final clamped = newScore.clamp(0, maxStormRushXp);
    final prevBest = extractStormRushBestXp(prevQuests);
    final bestRushXp = clamped > prevBest ? clamped : prevBest;
    final deltaAwarded = (bestRushXp - prevBest).clamp(0, maxStormRushXp);
    final nonRush = prevQuests
        .where((q) => q != stormRush && !q.startsWith('storm_rush_xp:'))
        .toList();
    final nextQuests = bestRushXp > 0
        ? <String>[
            ...nonRush,
            'storm_rush_xp:$bestRushXp',
            if (bestRushXp >= maxStormRushXp) stormRush,
          ]
        : nonRush;
    return (
      nextQuests: nextQuests,
      bestRushXp: bestRushXp,
      deltaAwarded: deltaAwarded,
    );
  }

  static int bonusXpFor(List<String> completedQuests) {
    var total = extractStormRushBestXp(completedQuests);
    if (completedQuests.contains(read2)) total += rewards[read2] ?? 3;
    if (completedQuests.contains(shareScore)) total += rewards[shareScore] ?? 2;
    return total.clamp(0, maxDailyBonusXp);
  }
}

class ScoreHistoryItem {
  const ScoreHistoryItem({
    required this.editionDate,
    required this.score,
    required this.totalRounds,
    this.bonusXp = 0,
  });

  final String editionDate;
  final int score;
  final int totalRounds;
  final int bonusXp;
}

class NetXpResult {
  const NetXpResult({
    required this.totalXp,
    required this.missedDaysPenalty,
  });

  final int totalXp;
  final int missedDaysPenalty;
}

class LeaderboardEntry {
  const LeaderboardEntry({
    required this.userId,
    required this.displayName,
    this.avatarUrl,
    required this.totalXp,
    required this.streak,
    required this.gamesPlayed,
    this.isMe = false,
  });

  final String userId;
  final String displayName;
  final String? avatarUrl;
  final int totalXp;
  final int streak;
  final int gamesPlayed;
  final bool isMe;

  factory LeaderboardEntry.fromJson(
    Map<String, dynamic> json, {
    String? currentUserId,
  }) {
    final uid = json['user_id']?.toString() ?? '';
    return LeaderboardEntry(
      userId: uid,
      displayName: (json['display_name']?.toString() ?? '').trim().isEmpty
          ? 'Drop Reader'
          : json['display_name'].toString().trim(),
      avatarUrl: json['avatar_url']?.toString(),
      totalXp: (json['total_xp'] as num?)?.toInt() ?? 0,
      streak: (json['streak'] as num?)?.toInt() ?? 0,
      gamesPlayed: (json['games_played'] as num?)?.toInt() ?? 0,
      isMe: json['is_me'] == true ||
          (currentUserId != null && uid.isNotEmpty && uid == currentUserId),
    );
  }
}

class SavedDayProgress {
  const SavedDayProgress({
    required this.editionDate,
    required this.roundIdx,
    required this.results,
  });

  final String editionDate;
  final int roundIdx;
  final List<bool> results;
}

class DailyGameStats {
  const DailyGameStats({
    this.streak = 0,
    this.totalXp = 0,
    this.missedDaysPenalty = 0,
    this.gamesPlayed = 0,
    this.playedToday = false,
    this.todayScore,
    this.todayResults = const [],
    this.todayBonusXp = 0,
    this.completedQuests = const [],
  });

  final int streak;
  final int totalXp;
  final int missedDaysPenalty;
  final int gamesPlayed;
  final bool playedToday;
  final int? todayScore;
  final List<bool> todayResults;
  final int todayBonusXp;
  final List<String> completedQuests;
}

class GameSaveResult {
  const GameSaveResult({
    required this.stats,
    required this.leaderboard,
    this.bonusAwarded = 0,
  });

  final DailyGameStats stats;
  final List<LeaderboardEntry> leaderboard;
  final int bonusAwarded;
}

class DailyGameData {
  const DailyGameData({
    required this.editionDate,
    required this.title,
    required this.rounds,
    this.rushRounds = const [],
    required this.stats,
    this.leaderboard = const [],
  });

  final String editionDate;
  final String title;
  final List<GameRound> rounds;
  final List<GameRound> rushRounds;
  final DailyGameStats stats;
  final List<LeaderboardEntry> leaderboard;
}

class DropRankTier {
  const DropRankTier({
    required this.id,
    required this.name,
    required this.emoji,
    required this.minXp,
    this.nextMinXp,
  });

  final String id;
  final String name;
  final String emoji;
  final int minXp;
  final int? nextMinXp;
}

class DropRankProgress {
  const DropRankProgress({
    required this.current,
    required this.next,
    required this.progress,
    required this.overallProgress,
    required this.xpToNext,
  });

  final DropRankTier current;
  final DropRankTier? next;
  final double progress;
  final double overallProgress;
  final int xpToNext;
}

class DropGameEngine {
  static const int dailyCompletionXp = 5;
  static const int perfectMythBustBonusXp = 1;
  static const int missedDayPenaltyXp = 2;

  static const List<DropRankTier> tiers = [
    DropRankTier(
      id: 'dewdrop',
      name: 'Dewdrop',
      emoji: '💧',
      minXp: 0,
      nextMinXp: 100,
    ),
    DropRankTier(
      id: 'rainmaker',
      name: 'Rainmaker',
      emoji: '🌧️',
      minXp: 100,
      nextMinXp: 250,
    ),
    DropRankTier(
      id: 'hailstorm',
      name: 'Hailstorm',
      emoji: '🌨️',
      minXp: 250,
      nextMinXp: 500,
    ),
    DropRankTier(
      id: 'cloudburst',
      name: 'Cloudburst',
      emoji: '⛈️',
      minXp: 500,
      nextMinXp: 1000,
    ),
    DropRankTier(
      id: 'hurricane',
      name: 'Hurricane',
      emoji: '🌀',
      minXp: 1000,
    ),
  ];

  static DropRankProgress getRank(int totalXp) {
    final safeXp = totalXp < 0 ? 0 : totalXp;
    var index = 0;
    for (var i = 0; i < tiers.length; i++) {
      if (safeXp >= tiers[i].minXp) {
        index = i;
      }
    }
    final current = tiers[index];
    final next = index + 1 < tiers.length ? tiers[index + 1] : null;
    final tierSegments = tiers.length - 1;

    if (next == null) {
      return DropRankProgress(
        current: current,
        next: null,
        progress: 1.0,
        overallProgress: 1.0,
        xpToNext: 0,
      );
    }

    final span = (next.minXp - current.minXp).clamp(1, 100000);
    final earned = safeXp - current.minXp;
    final segmentFill = (earned / span).clamp(0.0, 1.0);
    final overallProgress =
        ((index + segmentFill) / tierSegments).clamp(0.04, 1.0);

    return DropRankProgress(
      current: current,
      next: next,
      progress: segmentFill.clamp(0.04, 1.0),
      overallProgress: overallProgress,
      xpToNext: (next.minXp - safeXp).clamp(0, 100000),
    );
  }

  /// Rules:
  /// - Complete today's game: +5 XP
  /// - All rounds / myths correct: +1 XP bonus (max +6 XP/day)
  /// - No points added/reduced mid-round
  static int calculateRunXp(int score, int totalRounds) {
    final allCorrect = totalRounds > 0 && score >= totalRounds;
    return dailyCompletionXp + (allCorrect ? perfectMythBustBonusXp : 0);
  }

  static int _daysBetween(String olderDate, String newerDate) {
    final older = DateTime.tryParse('${olderDate.substring(0, 10)}T00:00:00Z');
    final newer = DateTime.tryParse('${newerDate.substring(0, 10)}T00:00:00Z');
    if (older == null || newer == null) return 0;
    final diff = newer.difference(older).inDays;
    return diff > 0 ? diff : 0;
  }

  /// Deterministic net XP calculation across play history:
  /// - Each completed day: +5 XP (+1 XP if all correct)
  /// - Each missed day between played days (or strictly before today): -2 XP (floored at 0)
  static NetXpResult calculateNetXpAndPenalty(
    List<ScoreHistoryItem> history,
    String todayDate,
  ) {
    if (history.isEmpty) {
      return const NetXpResult(totalXp: 0, missedDaysPenalty: 0);
    }

    final byDate = <String, ScoreHistoryItem>{};
    for (final item in history) {
      final key = item.editionDate.length >= 10
          ? item.editionDate.substring(0, 10)
          : item.editionDate;
      if (key.length == 10) {
        byDate[key] = ScoreHistoryItem(
          editionDate: key,
          score: item.score,
          totalRounds: item.totalRounds,
          bonusXp: item.bonusXp,
        );
      }
    }

    final sortedAsc = byDate.values.toList()
      ..sort((a, b) => a.editionDate.compareTo(b.editionDate));

    var xp = 0;
    var totalPenalty = 0;
    String? prevDate;

    for (final entry in sortedAsc) {
      if (prevDate != null) {
        final gap = (_daysBetween(prevDate, entry.editionDate) - 1);
        if (gap > 0) {
          final penalty = gap * missedDayPenaltyXp;
          totalPenalty += penalty;
          xp = (xp - penalty).clamp(0, 1000000);
        }
      }
      final bonus = entry.bonusXp.clamp(0, DailyQuestIds.maxDailyBonusXp);
      xp += calculateRunXp(entry.score, entry.totalRounds) + bonus;
      prevDate = entry.editionDate;
    }

    if (prevDate != null && prevDate.compareTo(todayDate) < 0) {
      final missedSinceLast = _daysBetween(prevDate, todayDate) - 1;
      if (missedSinceLast > 0) {
        final penalty = missedSinceLast * missedDayPenaltyXp;
        totalPenalty += penalty;
        xp = (xp - penalty).clamp(0, 1000000);
      }
    }

    return NetXpResult(totalXp: xp, missedDaysPenalty: totalPenalty);
  }

  static String todayIstDate() {
    final ist = DateTime.now().toUtc().add(const Duration(hours: 5, minutes: 30));
    final y = ist.year.toString().padLeft(4, '0');
    final m = ist.month.toString().padLeft(2, '0');
    final d = ist.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  static String _prevDay(String dateStr) {
    final parsed = DateTime.tryParse('${dateStr}T00:00:00Z');
    if (parsed == null) return '';
    final prev = parsed.subtract(const Duration(days: 1));
    final y = prev.year.toString().padLeft(4, '0');
    final m = prev.month.toString().padLeft(2, '0');
    final d = prev.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  static int calculateStreak(List<String> editionDates, String todayDate) {
    final unique = editionDates
        .map((d) => d.length >= 10 ? d.substring(0, 10) : d)
        .toSet();
    if (unique.isEmpty) return 0;

    var cursor = unique.contains(todayDate) ? todayDate : _prevDay(todayDate);
    if (!unique.contains(cursor)) return 0;

    var streak = 0;
    while (unique.contains(cursor)) {
      streak++;
      cursor = _prevDay(cursor);
    }
    return streak;
  }

  static String buildShareScorecard({
    required String editionDate,
    required int score,
    required int totalRounds,
    required List<bool> results,
    required int streak,
    required DropRankTier rank,
    required String appUrl,
  }) {
    final xpEarned = calculateRunXp(score, totalRounds);
    final baseUrl = appUrl.replaceFirst(RegExp(r'/+$'), '');
    final gameUrl = '$baseUrl/game';
    return [
      'Yay! I scored +$xpEarned XP ($score/$totalRounds) today on Catch the Drop! Let\'s see how much you can earn — let\'s compete!🔥',
      '',
      'Play',
      gameUrl,
    ].join('\n');
  }
}
