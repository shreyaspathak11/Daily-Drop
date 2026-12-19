export interface GameRound {
  id: string;
  claim: string;
  is_real: boolean;
  explanation: string;
  drop_id: string | null;
  source_tag: string;
}

export type DailyQuestId = "storm_rush" | "read_2" | "share_score";

export const DAILY_QUEST_REWARDS: Record<DailyQuestId, number> = {
  storm_rush: 10,
  read_2: 3,
  share_score: 2,
};

export const MAX_STORM_RUSH_XP = 10;
export const MAX_DAILY_BONUS_XP = 15;

export function extractStormRushBestXp(quests: string[]): number {
  let best = 0;
  for (const q of quests) {
    if (q === "storm_rush") {
      best = Math.max(best, MAX_STORM_RUSH_XP);
    } else if (q.startsWith("storm_rush_xp:")) {
      const parsed = Number.parseInt(q.slice("storm_rush_xp:".length), 10);
      if (Number.isFinite(parsed)) {
        best = Math.max(best, Math.min(MAX_STORM_RUSH_XP, Math.max(0, parsed)));
      }
    }
  }
  return best;
}

export function mergeStormRushQuestEntries(
  quests: string[],
  newScore: number
): { nextQuests: string[]; bestRushXp: number; deltaAwarded: number } {
  const clamped = Math.min(MAX_STORM_RUSH_XP, Math.max(0, Math.round(newScore)));
  const prevBest = extractStormRushBestXp(quests);
  const bestRushXp = Math.max(prevBest, clamped);
  const deltaAwarded = Math.max(0, bestRushXp - prevBest);
  const nonRush = quests.filter(
    (q) => q !== "storm_rush" && !q.startsWith("storm_rush_xp:")
  );
  const nextQuests =
    bestRushXp > 0
      ? [
          ...nonRush,
          `storm_rush_xp:${bestRushXp}`,
          ...(bestRushXp >= MAX_STORM_RUSH_XP ? ["storm_rush"] : []),
        ]
      : nonRush;
  return { nextQuests, bestRushXp, deltaAwarded };
}

export function calculateBonusXpFromQuests(quests: string[]): number {
  let total = extractStormRushBestXp(quests);
  if (quests.includes("read_2")) total += DAILY_QUEST_REWARDS.read_2;
  if (quests.includes("share_score")) total += DAILY_QUEST_REWARDS.share_score;
  return Math.min(MAX_DAILY_BONUS_XP, total);
}

export interface DailyGameStats {
  streak: number;
  totalXp: number;
  missedDaysPenalty: number;
  gamesPlayed: number;
  playedToday: boolean;
  todayScore: number | null;
  todayResults: boolean[];
  todayBonusXp?: number;
  todayRushBestXp?: number;
  completedQuests?: string[];
}

export interface LeaderboardEntry {
  user_id: string;
  display_name: string;
  avatar_url: string | null;
  total_xp: number;
  streak: number;
  games_played: number;
  is_me?: boolean;
}

export interface DailyGameResponse {
  edition_date: string;
  title: string;
  rounds: GameRound[];
  rush_rounds?: GameRound[];
  stats: DailyGameStats;
  leaderboard: LeaderboardEntry[];
}

export interface DropRankTier {
  id: "dewdrop" | "rainmaker" | "hailstorm" | "cloudburst" | "hurricane";
  name: string;
  emoji: string;
  minXp: number;
  nextMinXp: number | null;
  accentClass: string;
}

export const DAILY_COMPLETION_XP = 5;
export const PERFECT_MYTH_BUST_BONUS_XP = 1;
export const MISSED_DAY_PENALTY_XP = 2;

export const DROP_RANK_TIERS: readonly DropRankTier[] = [
  {
    id: "dewdrop",
    name: "Dewdrop",
    emoji: "💧",
    minXp: 0,
    nextMinXp: 100,
    accentClass: "from-sky-400 to-cyan-300",
  },
  {
    id: "rainmaker",
    name: "Rainmaker",
    emoji: "🌧️",
    minXp: 100,
    nextMinXp: 250,
    accentClass: "from-cyan-400 to-blue-400",
  },
  {
    id: "hailstorm",
    name: "Hailstorm",
    emoji: "🌨️",
    minXp: 250,
    nextMinXp: 500,
    accentClass: "from-indigo-400 to-sky-400",
  },
  {
    id: "cloudburst",
    name: "Cloudburst",
    emoji: "⛈️",
    minXp: 500,
    nextMinXp: 1000,
    accentClass: "from-violet-400 to-indigo-400",
  },
  {
    id: "hurricane",
    name: "Hurricane",
    emoji: "🌀",
    minXp: 1000,
    nextMinXp: null,
    accentClass: "from-cyan-300 via-sky-400 to-emerald-400",
  },
] as const;

export function getPlayerRank(totalXp: number): {
  current: DropRankTier;
  next: DropRankTier | null;
  progressPct: number;
  overallProgressPct: number;
  xpToNext: number;
} {
  const safeXp = Math.max(0, Math.floor(totalXp));
  let idx = 0;
  for (let i = 0; i < DROP_RANK_TIERS.length; i += 1) {
    if (safeXp >= DROP_RANK_TIERS[i].minXp) {
      idx = i;
    }
  }
  const current = DROP_RANK_TIERS[idx];
  const next = DROP_RANK_TIERS[idx + 1] ?? null;

  // Overall ladder progress (0..100 across the 5 tiers for the video-style single track bar)
  const tierSegments = DROP_RANK_TIERS.length - 1;
  let segmentFill = 1;
  if (next) {
    const span = Math.max(1, next.minXp - current.minXp);
    segmentFill = Math.min(1, Math.max(0, (safeXp - current.minXp) / span));
  }
  const overallProgressPct = next
    ? Math.min(
        100,
        Math.max(4, Math.round(((idx + segmentFill) / tierSegments) * 100)),
      )
    : 100;

  if (!next) {
    return {
      current,
      next: null,
      progressPct: 100,
      overallProgressPct: 100,
      xpToNext: 0,
    };
  }
  const span = Math.max(1, next.minXp - current.minXp);
  const earned = safeXp - current.minXp;
  return {
    current,
    next,
    progressPct: Math.min(100, Math.max(4, Math.round((earned / span) * 100))),
    overallProgressPct,
    xpToNext: Math.max(0, next.minXp - safeXp),
  };
}

/**
 * Rules:
 * - Complete today's game: +5 XP
 * - All rounds / myths correct: +1 XP bonus (max +6 XP/day)
 * - No points added/reduced mid-round
 */
export function calculateRunXp(score: number, totalRounds: number): number {
  const allCorrect = totalRounds > 0 && score >= totalRounds;
  return DAILY_COMPLETION_XP + (allCorrect ? PERFECT_MYTH_BUST_BONUS_XP : 0);
}

function parseUtcDayMs(dateStr: string): number {
  return Date.parse(`${String(dateStr).slice(0, 10)}T00:00:00Z`);
}

function daysBetween(olderDate: string, newerDate: string): number {
  const diffMs = parseUtcDayMs(newerDate) - parseUtcDayMs(olderDate);
  if (!Number.isFinite(diffMs) || diffMs <= 0) return 0;
  return Math.round(diffMs / (24 * 60 * 60 * 1000));
}

function prevDateStr(dateStr: string): string {
  const dt = new Date(`${dateStr}T00:00:00Z`);
  dt.setUTCDate(dt.getUTCDate() - 1);
  return dt.toISOString().slice(0, 10);
}

export interface ScoreHistoryItem {
  editionDate: string;
  score: number;
  totalRounds: number;
  bonusXp?: number;
}

/**
 * Deterministic total XP calculation across play history:
 * - Each completed day: +5 XP (+1 XP if all correct)
 * - Each missed day between played days (or between last played day and yesterday): -2 XP (floored at 0)
 */
export function calculateNetXpAndPenalty(
  history: ScoreHistoryItem[],
  todayEditionDate: string,
): { totalXp: number; missedDaysPenalty: number } {
  if (history.length === 0) {
    return { totalXp: 0, missedDaysPenalty: 0 };
  }

  const byDate = new Map<string, ScoreHistoryItem>();
  for (const item of history) {
    const key = String(item.editionDate).slice(0, 10);
    if (key) byDate.set(key, { ...item, editionDate: key });
  }
  const sortedAsc = Array.from(byDate.values()).sort((a, b) =>
    a.editionDate.localeCompare(b.editionDate),
  );

  let xp = 0;
  let totalPenalty = 0;
  let prevDate: string | null = null;

  for (const entry of sortedAsc) {
    if (prevDate) {
      const gap = Math.max(0, daysBetween(prevDate, entry.editionDate) - 1);
      if (gap > 0) {
        const penalty = gap * MISSED_DAY_PENALTY_XP;
        totalPenalty += penalty;
        xp = Math.max(0, xp - penalty);
      }
    }
    const bonus = Math.min(
      MAX_DAILY_BONUS_XP,
      Math.max(0, Math.round(Number(entry.bonusXp) || 0))
    );
    xp += calculateRunXp(entry.score, entry.totalRounds) + bonus;
    prevDate = entry.editionDate;
  }

  // Apply -2 XP for each full missed day strictly before today
  if (prevDate && prevDate < todayEditionDate) {
    const missedSinceLast = Math.max(
      0,
      daysBetween(prevDate, todayEditionDate) - 1,
    );
    if (missedSinceLast > 0) {
      const penalty = missedSinceLast * MISSED_DAY_PENALTY_XP;
      totalPenalty += penalty;
      xp = Math.max(0, xp - penalty);
    }
  }

  return { totalXp: xp, missedDaysPenalty: totalPenalty };
}

export function calculateStreak(
  editionDates: string[],
  todayEditionDate: string,
): number {
  const uniqueSet = new Set(editionDates.map((d) => String(d).slice(0, 10)));
  if (uniqueSet.size === 0) return 0;

  let cursor = uniqueSet.has(todayEditionDate)
    ? todayEditionDate
    : prevDateStr(todayEditionDate);

  if (!uniqueSet.has(cursor)) return 0;

  let streak = 0;
  while (uniqueSet.has(cursor)) {
    streak += 1;
    cursor = prevDateStr(cursor);
  }
  return streak;
}

export function getTodayIstEditionDate(): string {
  const istMs = Date.now() + 5.5 * 60 * 60 * 1000;
  return new Date(istMs).toISOString().slice(0, 10);
}

export function buildShareScorecard(params: {
  editionDate: string;
  score: number;
  totalRounds: number;
  results: boolean[];
  streak: number;
  rank: DropRankTier;
  appUrl: string;
}): string {
  const xpEarned = calculateRunXp(params.score, params.totalRounds);
  const gameUrl = `${params.appUrl.replace(/\/+$/, "")}/game`;
  return [
    `Yay! I scored +${xpEarned} XP (${params.score}/${params.totalRounds}) today on Catch the Drop! Let's see how much you can earn — let's compete!🔥`,
    "",
    "Play",
    gameUrl,
  ].join("\n");
}
