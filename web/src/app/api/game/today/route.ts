import { NextResponse } from "next/server";

import {
  calculateBonusXpFromQuests,
  calculateNetXpAndPenalty,
  calculateRunXp,
  calculateStreak,
  DAILY_QUEST_REWARDS,
  extractStormRushBestXp,
  getTodayIstEditionDate,
  mergeStormRushQuestEntries,
  type DailyGameStats,
  type DailyQuestId,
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
    todayBonusXp: 0,
    todayRushBestXp: 0,
    completedQuests: [],
  };
  if (!userId) return empty;

  const supabase = createServiceSupabaseClient();
  if (!supabase) return empty;

  const { data: rows } = await supabase
    .from("game_scores")
    .select(
      "edition_date, score, total_rounds, xp_earned, bonus_xp, completed_quests, results"
    )
    .eq("user_id", userId)
    .order("edition_date", { ascending: false })
    .limit(365);

  const list = (rows ?? []) as Array<{
    edition_date: string;
    score: number;
    total_rounds: number;
    xp_earned: number;
    bonus_xp?: number;
    completed_quests?: string[];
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
      bonusXp: Number(r.bonus_xp) || 0,
    })),
    editionDate
  );
  const streak = calculateStreak(
    list.map((r) => r.edition_date),
    editionDate
  );

  const completedQuests = Array.isArray(todayRow?.completed_quests)
    ? todayRow!.completed_quests.filter(
        (q): q is string =>
          typeof q === "string" &&
          (q in DAILY_QUEST_REWARDS || q.startsWith("storm_rush_xp:"))
      )
    : [];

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
    todayBonusXp: Number(todayRow?.bonus_xp) || 0,
    todayRushBestXp: extractStormRushBestXp(completedQuests),
    completedQuests,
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

function buildStormRushRoundsFromDrops(
  drops: Array<{
    id: string;
    title: string;
    tags?: string[];
    summary_bullets?: string[];
  }>,
  excludeDropIds: Set<string>,
  seedKey: string
): GameRound[] {
  const mythTemplates = [
    (tag: string, topic: string) =>
      `Rumor: ${tag} canceled "${topic}" after regulators blocked all releases`,
    (tag: string, topic: string) =>
      `Claim: ${tag} is charging a mandatory $500/month fee for "${topic}"`,
    (tag: string, topic: string) =>
      `Rumor: Engineers shut down "${topic}" permanently due to a fatal bug`,
    (tag: string, topic: string) =>
      `Claim: ${tag} replaced its entire team with an offline 1990s mainframe for "${topic}"`,
  ];

  const pool = drops.filter((d) => !excludeDropIds.has(d.id));
  const source = pool.length >= 6 ? pool : drops;
  const rush: GameRound[] = [];

  for (let i = 0; i < source.length && rush.length < 10; i += 1) {
    const drop = source[i];
    const firstBullet =
      Array.isArray(drop.summary_bullets) && drop.summary_bullets[0]
        ? String(drop.summary_bullets[0]).trim()
        : drop.title;
    const tag =
      Array.isArray(drop.tags) && drop.tags[0]
        ? String(drop.tags[0]).toUpperCase().slice(0, 14)
        : "TECH";
    const shortTopic = drop.title.split(" ").slice(0, 5).join(" ").slice(0, 44);

    // Interleave 6 real stories + 4 myths deterministically per day
    const hash =
      seedKey.charCodeAt(seedKey.length - 1) + i * 7;
    const makeMyth = rush.length % 3 === 1 || (i >= 6 && rush.length % 2 === 1);

    if (makeMyth) {
      const tpl = mythTemplates[hash % mythTemplates.length];
      rush.push({
        id: `rush_${rush.length + 1}`,
        claim: tpl(tag, shortTopic).slice(0, 102),
        is_real: false,
        explanation: `False — real headline: ${drop.title.slice(0, 140)}`,
        drop_id: drop.id,
        source_tag: tag,
      });
    } else {
      rush.push({
        id: `rush_${rush.length + 1}`,
        claim: drop.title.slice(0, 96),
        is_real: true,
        explanation: firstBullet.slice(0, 180),
        drop_id: drop.id,
        source_tag: tag,
      });
    }
  }
  return rush.slice(0, 10);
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

  // Build 10 fast Storm Rush rounds from recent published stories (excluding today's main drop IDs when possible)
  let rushRounds: GameRound[] = [];
  if (supabase) {
    const { data: archiveDrops } = await supabase
      .from("drops")
      .select("id, title, tags, summary_bullets")
      .eq("status", "published")
      .order("published_at", { ascending: false, nullsFirst: false })
      .limit(24);

    if (archiveDrops && archiveDrops.length > 0) {
      const mainIds = new Set(
        rounds.map((r) => r.drop_id).filter((id): id is string => Boolean(id))
      );
      rushRounds = buildStormRushRoundsFromDrops(
        archiveDrops as Array<{
          id: string;
          title: string;
          tags?: string[];
          summary_bullets?: string[];
        }>,
        mainIds,
        editionDate
      );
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
    rush_rounds: rushRounds,
    stats,
    leaderboard,
  });
}

export async function POST(request: Request) {
  const editionDate = getTodayIstEditionDate();
  const profile = await getActiveProfile();
  if (!profile?.id) {
    return NextResponse.json(
      { error: "Sign in required to play and save XP." },
      { status: 401 }
    );
  }

  try {
    const body = (await request.json()) as {
      action?: "save_run" | "claim_quest";
      questId?: string;
      rushScore?: number;
      editionDate?: string;
      score?: number;
      totalRounds?: number;
      results?: boolean[];
    };
    const targetDate =
      typeof body.editionDate === "string" && /^\d{4}-\d{2}-\d{2}$/.test(body.editionDate)
        ? body.editionDate
        : editionDate;

    const supabase = createServiceSupabaseClient();

    // 1. Daily Quest / Storm Rush bonus XP claim (idempotent, strictly capped at 15 XP/day)
    if (body.action === "claim_quest") {
      const questId = String(body.questId || "");
      if (!(questId in DAILY_QUEST_REWARDS)) {
        return NextResponse.json({ error: "Invalid quest ID." }, { status: 400 });
      }

      let bonusAwarded = 0;
      if (profile?.id && supabase) {
        const { data: existing } = await supabase
          .from("game_scores")
          .select("score, total_rounds, xp_earned, results, completed_quests")
          .eq("user_id", profile.id)
          .eq("edition_date", targetDate)
          .maybeSingle();

        const prevQuests = Array.isArray(existing?.completed_quests)
          ? (existing!.completed_quests as string[])
          : [];

        let nextQuests: string[];
        if (questId === "storm_rush") {
          const rushScore = Number.isFinite(Number(body.rushScore))
            ? Number(body.rushScore)
            : 10;
          const merged = mergeStormRushQuestEntries(prevQuests, rushScore);
          nextQuests = merged.nextQuests;
          bonusAwarded = merged.deltaAwarded;
        } else {
          const alreadyClaimed = prevQuests.includes(questId);
          nextQuests = alreadyClaimed ? prevQuests : [...prevQuests, questId];
          bonusAwarded = alreadyClaimed
            ? 0
            : DAILY_QUEST_REWARDS[questId as DailyQuestId];
        }
        const nextBonusXp = calculateBonusXpFromQuests(nextQuests);

        if (existing) {
          await supabase
            .from("game_scores")
            .update({
              bonus_xp: nextBonusXp,
              completed_quests: nextQuests,
            })
            .eq("user_id", profile.id)
            .eq("edition_date", targetDate);
        } else {
          await supabase.from("game_scores").insert({
            user_id: profile.id,
            edition_date: targetDate,
            score: 0,
            total_rounds: 6,
            xp_earned: 5,
            bonus_xp: nextBonusXp,
            completed_quests: nextQuests,
            results: [],
            played_at: new Date().toISOString(),
          });
        }
      }

      const [stats, leaderboard] = await Promise.all([
        loadUserStats(profile?.id ?? null, editionDate),
        loadLeaderboard(editionDate, profile?.id ?? null),
      ]);
      return NextResponse.json({
        saved: Boolean(profile?.id),
        questId,
        bonusAwarded,
        stats,
        leaderboard,
      });
    }

    // 2. Main daily Catch the Drop completion save (preserves existing bonus_xp & completed_quests)
    const totalRounds = Math.max(1, Math.min(10, Math.round(Number(body.totalRounds) || 6)));
    const score = Math.max(0, Math.min(totalRounds, Math.round(Number(body.score) || 0)));
    const results = Array.isArray(body.results)
      ? body.results.slice(0, totalRounds).map(Boolean)
      : [];
    const xpEarned = calculateRunXp(score, totalRounds);

    if (profile?.id && supabase) {
      const { data: existing } = await supabase
        .from("game_scores")
        .select("bonus_xp, completed_quests")
        .eq("user_id", profile.id)
        .eq("edition_date", targetDate)
        .maybeSingle();

      await supabase.from("game_scores").upsert(
        {
          user_id: profile.id,
          edition_date: targetDate,
          score,
          total_rounds: totalRounds,
          xp_earned: xpEarned,
          bonus_xp: Number(existing?.bonus_xp) || 0,
          completed_quests: Array.isArray(existing?.completed_quests)
            ? existing!.completed_quests
            : [],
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
