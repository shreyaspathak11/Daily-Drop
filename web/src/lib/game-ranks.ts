export interface GameRound {
  id: string;
  claim: string;
  is_real: boolean;
  explanation: string;
  drop_id: string | null;
  source_tag: string;
}

export interface DailyGameStats {
  streak: number;
  totalXp: number;
  gamesPlayed: number;
  playedToday: boolean;
  todayScore: number | null;
  todayResults: boolean[];
}

export interface DailyGameResponse {
  edition_date: string;
  title: string;
  rounds: GameRound[];
  stats: DailyGameStats;
}

export interface DropRankTier {
  id: "dewdrop" | "rainmaker" | "cloudburst" | "tsunami";
  name: string;
  emoji: string;
  minXp: number;
  nextMinXp: number | null;
  accentClass: string;
}

export const DROP_RANK_TIERS: readonly DropRankTier[] = [
  {
    id: "dewdrop",
    name: "Dewdrop",
    emoji: "💧",
    minXp: 0,
    nextMinXp: 250,
    accentClass: "from-sky-400 to-cyan-300",
  },
  {
    id: "rainmaker",
    name: "Rainmaker",
    emoji: "🌧️",
    minXp: 250,
    nextMinXp: 700,
    accentClass: "from-indigo-400 to-sky-400",
  },
  {
    id: "cloudburst",
    name: "Cloudburst",
    emoji: "⛈️",
    minXp: 700,
    nextMinXp: 1500,
    accentClass: "from-violet-400 to-indigo-400",
  },
  {
    id: "tsunami",
    name: "Tsunami",
    emoji: "🌊",
    minXp: 1500,
    nextMinXp: null,
    accentClass: "from-cyan-300 via-sky-400 to-emerald-400",
  },
] as const;

export function getPlayerRank(totalXp: number): {
  current: DropRankTier;
  next: DropRankTier | null;
  progressPct: number;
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
  if (!next) {
    return { current, next: null, progressPct: 100, xpToNext: 0 };
  }
  const span = Math.max(1, next.minXp - current.minXp);
  const earned = safeXp - current.minXp;
  return {
    current,
    next,
    progressPct: Math.min(100, Math.max(4, Math.round((earned / span) * 100))),
    xpToNext: Math.max(0, next.minXp - safeXp),
  };
}

export function calculateRunXp(score: number, totalRounds: number): number {
  const safeScore = Math.max(0, score);
  const completionBonus = 30;
  const perfectBonus = totalRounds > 0 && safeScore >= totalRounds ? 25 : 0;
  return safeScore * 20 + completionBonus + perfectBonus;
}

function prevDateStr(dateStr: string): string {
  const dt = new Date(`${dateStr}T00:00:00Z`);
  dt.setUTCDate(dt.getUTCDate() - 1);
  return dt.toISOString().slice(0, 10);
}

export function calculateStreak(
  editionDates: string[],
  todayEditionDate: string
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
  const droplets = params.results.map((ok) => (ok ? "💧" : "❌")).join("");
  return [
    `Daily Drop · Catch the Drop (${params.editionDate})`,
    `${droplets}  ${params.score}/${params.totalRounds}`,
    `${params.rank.emoji} Rank: ${params.rank.name} · 🔥 ${params.streak}-day streak`,
    `Play today's 60s tech news game: ${params.appUrl}`,
  ].join("\n");
}
