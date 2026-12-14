import { DEFAULT_DAILY_TOKEN_LIMIT } from "@/lib/constants";
import { compareByDayAndPriority } from "@/lib/priority";
import { REACTION_METADATA } from "@/lib/reactions";
import { DEFAULT_AUTOMATION_SETTINGS } from "@/lib/schedule-constants";
import { buildWeeklyActivity, hydrateDrop } from "@/lib/services/drop-hydrator";
import { normalizeAutomationRow } from "@/lib/services/schedule-service";
import {
  createServerSupabaseClient,
  createServiceSupabaseClient,
} from "@/lib/supabase/server";
import type {
  ActivityEvent,
  AdminOverviewData,
  AgentRun,
  AutomationSettings,
  Drop,
  DropStatus,
  DropWithMeta,
  Profile,
  Reaction,
} from "@/types/database";

const LATEST_FETCH_WINDOW_MS = 90 * 60 * 1000; // 90 min groups sequential multi-channel fetches

function getIstDateKey(iso: string): string {
  const ms = Date.parse(iso);
  if (Number.isNaN(ms)) return "1970-01-01";
  const ist = new Date(ms + 5.5 * 60 * 60 * 1000);
  return ist.toISOString().slice(0, 10);
}

/**
 * Ranks stories by fetch day (newest day first), then by a composite of
 * interestingness (AI priority) + freshness within that day so new & interesting
 * stories always float to the top.
 */
function rankEditorialDrops(items: DropWithMeta[]): DropWithMeta[] {
  const nowMs = Date.now();
  return [...items].sort((a, b) => {
    const dayA = getIstDateKey(a.created_at);
    const dayB = getIstDateKey(b.created_at);
    if (dayA !== dayB) return dayB.localeCompare(dayA);

    const ageHoursA = Math.max(0, (nowMs - Date.parse(a.created_at)) / 3_600_000);
    const ageHoursB = Math.max(0, (nowMs - Date.parse(b.created_at)) / 3_600_000);
    const freshnessBoostA = Math.max(0, 18 - ageHoursA * 1.5);
    const freshnessBoostB = Math.max(0, 18 - ageHoursB * 1.5);

    const scoreA = a.ai_priority_score + freshnessBoostA;
    const scoreB = b.ai_priority_score + freshnessBoostB;
    if (Math.abs(scoreB - scoreA) > 0.5) return scoreB - scoreA;
    return Date.parse(b.created_at) - Date.parse(a.created_at);
  });
}

function resolveLatestFetchCutoff(
  runs: AgentRun[],
  pendingNonFriend: DropWithMeta[]
): { cutoffMs: number; latestFetchAt: string | null } {
  const latestRun = runs.find(
    (run) => run.status === "success" && run.stories_fetched > 0
  );
  if (latestRun?.started_at) {
    const runMs = Date.parse(latestRun.started_at);
    if (!Number.isNaN(runMs)) {
      return {
        cutoffMs: runMs - LATEST_FETCH_WINDOW_MS,
        latestFetchAt: latestRun.started_at,
      };
    }
  }

  if (pendingNonFriend.length > 0) {
    const newestCreatedAt = pendingNonFriend.reduce((latest, item) =>
      Date.parse(item.created_at) > Date.parse(latest) ? item.created_at : latest,
      pendingNonFriend[0].created_at
    );
    const newestMs = Date.parse(newestCreatedAt);
    return {
      cutoffMs: newestMs - LATEST_FETCH_WINDOW_MS,
      latestFetchAt: newestCreatedAt,
    };
  }

  return { cutoffMs: 0, latestFetchAt: null };
}

export async function getAdminOverview(): Promise<AdminOverviewData> {
  const dailyTokenLimit = DEFAULT_DAILY_TOKEN_LIMIT;
  const supabase =
    createServiceSupabaseClient() ?? (await createServerSupabaseClient());

  if (!supabase) {
    return {
      demoMode: false,
      agentRuns: [],
      dailyTokensUsed: 0,
      dailyTokenLimit,
      totalStoriesCrawledToday: 0,
      latestFetchAt: null,
      unpostedDrops: [],
      drafts: [],
      scheduledDrops: [],
      publishedDrops: [],
      friendSubmissions: [],
      weeklyActivity: [],
      recentActivity: [],
      activeMembersToday: 0,
      totalMembers: 0,
      automationSettings: { ...DEFAULT_AUTOMATION_SETTINGS },
    };
  }

  const [
    { data: drops },
    { data: reactions },
    { data: comments },
    { data: profiles },
    { data: agentRuns },
    { data: scheduleRow },
  ] = await Promise.all([
    supabase
      .from("drops")
      .select("*")
      .neq("status", "rejected")
      .order("created_at", { ascending: false })
      .limit(180),
    supabase
      .from("reactions")
      .select("*")
      .order("created_at", { ascending: false })
      .limit(300),
    supabase
      .from("comments")
      .select("id, drop_id, user_id, content, created_at")
      .order("created_at", { ascending: false })
      .limit(200),
    supabase.from("profiles").select("id, email, display_name, avatar_url, role, created_at"),
    supabase
      .from("agent_runs")
      .select("*")
      .order("started_at", { ascending: false })
      .limit(20),
    supabase
      .from("automation_settings")
      .select("*")
      .eq("id", "default")
      .maybeSingle(),
  ]);

  const dropList = (drops as Drop[] | null) ?? [];
  const reactionList = (reactions as Reaction[] | null) ?? [];
  const commentList =
    (comments as Array<{
      id: string;
      drop_id: string;
      user_id: string;
      content: string;
      created_at: string;
    }> | null) ?? [];
  const profileList = (profiles as Profile[] | null) ?? [];

  const profileById = new Map(profileList.map((p) => [p.id, p]));
  const dropById = new Map(dropList.map((d) => [d.id, d]));

  const commentCounts = new Map<string, number>();
  for (const row of commentList) {
    commentCounts.set(row.drop_id, (commentCounts.get(row.drop_id) ?? 0) + 1);
  }

  const hydrated = dropList.map((drop) =>
    hydrateDrop(drop, profileList, reactionList, commentCounts, null)
  );

  const runs = (agentRuns as AgentRun[] | null) ?? [];
  const dailyTokensUsed = runs.reduce(
    (sum, run) => sum + (run.tokens_used || 0),
    0
  );
  const totalStoriesCrawledToday = runs.reduce(
    (sum, run) => sum + (run.stories_fetched || 0),
    0
  );

  // Split pending AI stories into:
  // 1) unpostedDrops: freshly fetched in the latest fetch window
  // 2) drafts: older unposted stories from prior fetches (safe to archive/clean)
  const pendingAiDrops = hydrated.filter(
    (d) => d.status === "draft" && d.source !== "friend"
  );
  const { cutoffMs, latestFetchAt } = resolveLatestFetchCutoff(runs, pendingAiDrops);

  const rawUnposted: DropWithMeta[] = [];
  const rawOlderDrafts: DropWithMeta[] = [];
  for (const item of pendingAiDrops) {
    const createdMs = Date.parse(item.created_at);
    if (!Number.isNaN(createdMs) && cutoffMs > 0 && createdMs >= cutoffMs) {
      rawUnposted.push(item);
    } else {
      rawOlderDrafts.push(item);
    }
  }

  // Build recent activity directly from the already-fetched rows (avoids 2x DB scans)
  const cutoff24h = Date.now() - 24 * 60 * 60 * 1000;
  const activeUserIds = new Set<string>();
  const activityEvents: ActivityEvent[] = [];

  for (const r of reactionList.slice(0, 20)) {
    const actor = profileById.get(r.user_id);
    const drop = dropById.get(r.drop_id);
    if (Date.parse(r.created_at) >= cutoff24h) activeUserIds.add(r.user_id);
    if (!drop) continue;
    const label = REACTION_METADATA[r.emoji]?.label;
    activityEvents.push({
      id: `reaction-${r.id}`,
      type: "reaction",
      actor_name: actor?.display_name ?? "Member",
      actor_avatar: actor?.avatar_url ?? null,
      drop_id: r.drop_id,
      drop_title: drop.title,
      detail: label
        ? `marked ${label} (${r.emoji}) on "${drop.title}"`
        : `reacted ${r.emoji} to "${drop.title}"`,
      emoji: r.emoji,
      created_at: r.created_at,
    });
  }

  for (const c of commentList.slice(0, 20)) {
    const actor = profileById.get(c.user_id);
    const drop = dropById.get(c.drop_id);
    if (Date.parse(c.created_at) >= cutoff24h) activeUserIds.add(c.user_id);
    if (!drop) continue;
    activityEvents.push({
      id: `comment-${c.id}`,
      type: "comment",
      actor_name: actor?.display_name ?? "Member",
      actor_avatar: actor?.avatar_url ?? null,
      drop_id: c.drop_id,
      drop_title: drop.title,
      detail: `commented on "${drop.title}": "${c.content.slice(0, 80)}"`,
      created_at: c.created_at,
    });
  }

  activityEvents.sort((a, b) => Date.parse(b.created_at) - Date.parse(a.created_at));

  const publishedDrops = hydrated
    .filter((d) => d.status === "published")
    .sort(compareByDayAndPriority);

  return {
    demoMode: false,
    agentRuns: runs,
    dailyTokensUsed,
    dailyTokenLimit,
    totalStoriesCrawledToday,
    latestFetchAt,
    unpostedDrops: rankEditorialDrops(rawUnposted),
    drafts: rankEditorialDrops(rawOlderDrafts),
    friendSubmissions: rankEditorialDrops(
      hydrated.filter((d) => d.status === "draft" && d.source === "friend")
    ),
    scheduledDrops: rankEditorialDrops(
      hydrated.filter((d) => d.status === "scheduled")
    ),
    publishedDrops,
    weeklyActivity: buildWeeklyActivity(dropList, commentList, reactionList),
    recentActivity: activityEvents.slice(0, 8),
    activeMembersToday: activeUserIds.size,
    totalMembers: profileList.length,
    automationSettings: normalizeAutomationRow(
      scheduleRow as Partial<AutomationSettings> | null
    ),
  };
}

export async function getDropByIdAdmin(dropId: string): Promise<Drop | null> {
  const supabase = createServiceSupabaseClient();
  if (!supabase) return null;

  const { data } = await supabase
    .from("drops")
    .select("*")
    .eq("id", dropId)
    .maybeSingle();

  return (data as Drop | null) ?? null;
}

export async function updateDropAdmin(
  dropId: string,
  patch: Partial<{
    title: string;
    summary_bullets: string[];
    tags: string[];
    ai_priority_score: number;
    status: DropStatus;
    og_image_url: string | null;
  }>
): Promise<{ drop: Drop | null; error?: string }> {
  const supabase = createServiceSupabaseClient();
  if (!supabase) return { drop: null };

  // Hard guard: NEVER allow deleting/rejecting a posted story from the database.
  // Admin IS allowed to move a posted story back to "draft" (preserving it in Supabase).
  if (patch.status === "rejected") {
    const existing = await getDropByIdAdmin(dropId);
    if (existing?.status === "published") {
      return {
        drop: null,
        error:
          "Posted stories cannot be deleted. Move it to Draft instead to keep it safely in the database.",
      };
    }
  }

  const updatePayload: Record<string, unknown> = { ...patch };
  if (patch.status === "published") {
    updatePayload.published_at = new Date().toISOString();
  } else if (patch.status === "draft") {
    updatePayload.published_at = null;
  }

  const { data } = await supabase
    .from("drops")
    .update(updatePayload)
    .eq("id", dropId)
    .select("*")
    .maybeSingle();

  return { drop: (data as Drop | null) ?? null };
}

export async function cleanupOldDraftDrops(options: {
  mode: "older_than_latest_fetch" | "older_than_48h" | "all_drafts" | "selected_ids";
  cutoffIso?: string | null;
  dropIds?: string[];
}): Promise<number> {
  const supabase = createServiceSupabaseClient();
  if (!supabase) return 0;

  // Always strictly restrict to status = 'draft' so posted stories are NEVER touched or deleted.
  if (options.mode === "selected_ids") {
    const ids = (options.dropIds ?? []).filter(Boolean);
    if (ids.length === 0) return 0;
    const { data } = await supabase
      .from("drops")
      .update({ status: "rejected" })
      .eq("status", "draft")
      .in("id", ids)
      .select("id");
    return Array.isArray(data) ? data.length : 0;
  }

  let query = supabase
    .from("drops")
    .update({ status: "rejected" })
    .eq("status", "draft")
    .neq("source", "friend");

  if (options.mode === "older_than_48h") {
    const cutoff = new Date(Date.now() - 48 * 60 * 60 * 1000).toISOString();
    query = query.lt("created_at", cutoff);
  } else if (options.mode === "older_than_latest_fetch" && options.cutoffIso) {
    query = query.lt("created_at", options.cutoffIso);
  }

  const { data } = await query.select("id");
  return Array.isArray(data) ? data.length : 0;
}

export async function publishAllScheduledDrops(): Promise<Drop[]> {
  const supabase = createServiceSupabaseClient();
  if (!supabase) return [];

  const { data } = await supabase
    .from("drops")
    .update({ status: "published", published_at: new Date().toISOString() })
    .eq("status", "scheduled")
    .select("*");

  return (data as Drop[] | null) ?? [];
}
