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

class DailyGameStats {
  const DailyGameStats({
    this.streak = 0,
    this.totalXp = 0,
    this.gamesPlayed = 0,
    this.playedToday = false,
    this.todayScore,
    this.todayResults = const [],
  });

  final int streak;
  final int totalXp;
  final int gamesPlayed;
  final bool playedToday;
  final int? todayScore;
  final List<bool> todayResults;
}

class DailyGameData {
  const DailyGameData({
    required this.editionDate,
    required this.title,
    required this.rounds,
    required this.stats,
  });

  final String editionDate;
  final String title;
  final List<GameRound> rounds;
  final DailyGameStats stats;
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
    required this.xpToNext,
  });

  final DropRankTier current;
  final DropRankTier? next;
  final double progress;
  final int xpToNext;
}

class DropGameEngine {
  static const List<DropRankTier> tiers = [
    DropRankTier(
      id: 'dewdrop',
      name: 'Dewdrop',
      emoji: '💧',
      minXp: 0,
      nextMinXp: 250,
    ),
    DropRankTier(
      id: 'rainmaker',
      name: 'Rainmaker',
      emoji: '🌧️',
      minXp: 250,
      nextMinXp: 700,
    ),
    DropRankTier(
      id: 'cloudburst',
      name: 'Cloudburst',
      emoji: '⛈️',
      minXp: 700,
      nextMinXp: 1500,
    ),
    DropRankTier(
      id: 'tsunami',
      name: 'Tsunami',
      emoji: '🌊',
      minXp: 1500,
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
    if (next == null) {
      return DropRankProgress(
        current: current,
        next: null,
        progress: 1.0,
        xpToNext: 0,
      );
    }
    final span = (next.minXp - current.minXp).clamp(1, 100000);
    final earned = safeXp - current.minXp;
    return DropRankProgress(
      current: current,
      next: next,
      progress: (earned / span).clamp(0.04, 1.0),
      xpToNext: (next.minXp - safeXp).clamp(0, 100000),
    );
  }

  static int calculateRunXp(int score, int totalRounds) {
    final safeScore = score < 0 ? 0 : score;
    final perfectBonus = totalRounds > 0 && safeScore >= totalRounds ? 25 : 0;
    return safeScore * 20 + 30 + perfectBonus;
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
    final icons = results.map((ok) => ok ? '💧' : '❌').join();
    return [
      'Daily Drop · Catch the Drop ($editionDate)',
      '$icons  $score/$totalRounds',
      '${rank.emoji} Rank: ${rank.name} · 🔥 $streak-day streak',
      'Play today\'s 60s tech news game: $appUrl',
    ].join('\n');
  }
}
