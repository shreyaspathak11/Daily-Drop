import { NextResponse } from "next/server";

import {
  calculateNetXpAndPenalty,
  calculateRunXp,
  calculateStreak,
  getTodayIstEditionDate,
  type DailyGameStats,
  type GameRound,
  type LeaderboardEntry,
} from "@/lib/game-ranks";
import { getActiveProfile } from "@/lib/session";
import { createServiceSupabaseClient } from "@/lib/supabase/server";

async function loadLeaderboard(
  editionDate: string,
  currentUserId: string | null
): Promise<LeaderboardEntry[]> {
  const supabase = createServiceSupabaseClient();
  if (!supabase) return [];
  try {
    const { data, error } = await supabase.rpc("get_game_leaderboard", {
      p_today: editionDate,
    });
    if (error || !Array.isArray(data)) return [];
    return (data as LeaderboardEntry[]).map((row) => ({
      user_id: String(row.user_id),
      display_name: String(row.display_name || "Player"),
      avatar_url: row.avatar_url ?? null,
      total_xp: Number(row.total_xp) || 0,
      streak: Number(row.streak) || 0,
      games_played: Number(row.games_played) || 0,
      is_me: Boolean(currentUserId && String(row.user_id) === currentUserId),
    }));
  } catch {
    return [];
  }
}

async function loadUserStats(
  userId: string | null,
  editionDate: string
): Promise<DailyGameStats> {
  const empty: DailyGameStats = {
    streak: 0,
    totalXp: 0,
    missedDaysPenalty: 0,
    gamesPlayed: 0,
    playedToday: false,
    todayScore: null,
    todayResults: [],
  };
  if (!userId) return empty;

  const supabase = createServiceSupabaseClient();
  if (!supabase) return empty;

  const { data: rows } = await supabase
    .from("game_scores")
    .select("edition_date, score, total_rounds, xp_earned, results")
    .eq("user_id", userId)
    .order("edition_date", { ascending: false })
    .limit(365);

  const list = (rows ?? []) as Array<{
    edition_date: string;
    score: number;
    total_rounds: number;
    xp_earned: number;
    results: boolean[];
  }>;

  if (list.length === 0) return empty;

  const todayRow = list.find(
    (r) => String(r.edition_date).slice(0, 10) === editionDate
  );
  const { totalXp, missedDaysPenalty } = calculateNetXpAndPenalty(
    list.map((r) => ({
      editionDate: r.edition_date,
      score: Number(r.score) || 0,
      totalRounds: Number(r.total_rounds) || 6,
    })),
    editionDate
  );
  const streak = calculateStreak(
    list.map((r) => r.edition_date),
    editionDate
  );

  return {
    streak,
    totalXp,
    missedDaysPenalty,
    gamesPlayed: list.length,
    playedToday: Boolean(todayRow),
    todayScore: todayRow ? Number(todayRow.score) : null,
    todayResults: Array.isArray(todayRow?.results)
      ? todayRow!.results.map(Boolean)
      : [],
  };
}

function buildFallbackRoundsFromDrops(
  drops: Array<{
    id: string;
    title: string;
    tags?: string[];
    summary_bullets?: string[];
  }>
): GameRound[] {
  const rounds: GameRound[] = [];
  for (let i = 0; i < Math.min(drops.length, 5); i += 1) {
    const drop = drops[i];
    const firstBullet =
      Array.isArray(drop.summary_bullets) && drop.summary_bullets[0]
        ? String(drop.summary_bullets[0]).trim()
        : drop.title;
    const tag =
      Array.isArray(drop.tags) && drop.tags[0]
        ? String(drop.tags[0]).toUpperCase().slice(0, 16)
        : "TECH";

    rounds.push({
      id: `r${rounds.length + 1}`,
      claim: drop.title.slice(0, 95),
      is_real: true,
      explanation: firstBullet.slice(0, 180),
      drop_id: drop.id,
      source_tag: tag,
    });

    if ((i === 1 || i === 3) && rounds.length < 6) {
      rounds.push({
        id: `r${rounds.length + 1}`,
        claim: `Rumor: ${tag} teams announced a complete shutdown of today's launch`,
        is_real: false,
        explanation: `False — today's real story was: ${firstBullet.slice(0, 145)}`,
        drop_id: drop.id,
        source_tag: tag,
      });
    }
    if (rounds.length >= 6) break;
  }
  return rounds.slice(0, 6);
}

export async function GET() {
  const editionDate = getTodayIstEditionDate();
  const profile = await getActiveProfile();
  const supabase = createServiceSupabaseClient();

  let title = "Catch the Drop";
  let rounds: GameRound[] = [];

  if (supabase) {
    const { data: cached } = await supabase
      .from("daily_drop_games")
      .select("edition_date, title, rounds")
      .eq("edition_date", editionDate)
      .maybeSingle();

    if (cached && Array.isArray(cached.rounds) && cached.rounds.length > 0) {
      title = String(cached.title || "Catch the Drop");
      rounds = cached.rounds as GameRound[];
    }
  }

  // Generate once via agent-service if not yet cached for today
  if (rounds.length === 0) {
    const agentUrl = (process.env.AGENT_SERVICE_URL || "").trim().replace(/\/$/, "");
    if (agentUrl) {
      try {
        const controller = new AbortController();
        const timer = setTimeout(() => controller.abort(), 14_000);
        const resp = await fetch(`${agentUrl}/game/today`, {
          cache: "no-store",
          signal: controller.signal,
        });
        clearTimeout(timer);
        if (resp.ok) {
          const data = (await resp.json()) as {
            title?: string;
            rounds?: GameRound[];
          };
          if (Array.isArray(data.rounds) && data.rounds.length > 0) {
            title = data.title || "Catch the Drop";
            rounds = data.rounds;
          }
        }
      } catch {
        // Fall through to deterministic fallback from published drops
      }
    }
  }

  // Deterministic fallback directly from today's top published drops
  if (rounds.length === 0 && supabase) {
    const { data: drops } = await supabase
      .from("drops")
      .select("id, title, tags, summary_bullets")
      .eq("status", "published")
      .order("published_at", { ascending: false, nullsFirst: false })
      .order("ai_priority_score", { ascending: false })
      .limit(5);

    if (drops && drops.length > 0) {
      rounds = buildFallbackRoundsFromDrops(
        drops as Array<{
          id: string;
          title: string;
          tags?: string[];
          summary_bullets?: string[];
        }>
      );
      await supabase
        .from("daily_drop_games")
        .upsert(
          {
            edition_date: editionDate,
            title,
            drop_ids: drops.map((d) => d.id),
            rounds,
            provider_used: "web-fallback",
          },
          { onConflict: "edition_date" }
        )
        .then(() => undefined);
    }
  }

  const [stats, leaderboard] = await Promise.all([
    loadUserStats(profile?.id ?? null, editionDate),
    loadLeaderboard(editionDate, profile?.id ?? null),
  ]);
  return NextResponse.json({
    edition_date: editionDate,
    title,
    rounds,
    stats,
    leaderboard,
  });
}

export async function POST(request: Request) {
  const editionDate = getTodayIstEditionDate();
  const profile = await getActiveProfile();

  try {
    const body = (await request.json()) as {
      editionDate?: string;
      score?: number;
      totalRounds?: number;
      results?: boolean[];
    };
    const targetDate =
      typeof body.editionDate === "string" && /^\d{4}-\d{2}-\d{2}$/.test(body.editionDate)
        ? body.editionDate
        : editionDate;
    const totalRounds = Math.max(1, Math.min(10, Math.round(Number(body.totalRounds) || 6)));
    const score = Math.max(0, Math.min(totalRounds, Math.round(Number(body.score) || 0)));
    const results = Array.isArray(body.results)
      ? body.results.slice(0, totalRounds).map(Boolean)
      : [];
    const xpEarned = calculateRunXp(score, totalRounds);

    const supabase = createServiceSupabaseClient();
    if (profile?.id && supabase) {
      await supabase.from("game_scores").upsert(
        {
          user_id: profile.id,
          edition_date: targetDate,
          score,
          total_rounds: totalRounds,
          xp_earned: xpEarned,
          results,
          played_at: new Date().toISOString(),
        },
        { onConflict: "user_id,edition_date" }
      );
    }

    const [stats, leaderboard] = await Promise.all([
      loadUserStats(profile?.id ?? null, editionDate),
      loadLeaderboard(editionDate, profile?.id ?? null),
    ]);
    return NextResponse.json({
      saved: Boolean(profile?.id),
      xpEarned,
      stats,
      leaderboard,
    });
  } catch {
    return NextResponse.json(
      { error: "Failed to save game score." },
      { status: 500 }
    );
  }
}
