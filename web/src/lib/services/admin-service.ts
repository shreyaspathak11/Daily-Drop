import { DEFAULT_DAILY_TOKEN_LIMIT } from "@/lib/constants";
import { getActivityFeed } from "@/lib/services/activity-service";
import { buildWeeklyActivity, hydrateDrop } from "@/lib/services/drop-hydrator";
import {
  createServerSupabaseClient,
  createServiceSupabaseClient,
} from "@/lib/supabase/server";
import type {
  AdminOverviewData,
  AgentRun,
  Drop,
  DropStatus,
  Profile,
  Reaction,
} from "@/types/database";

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
      drafts: [],
      scheduledDrops: [],
      publishedDrops: [],
      friendSubmissions: [],
      weeklyActivity: [],
      recentActivity: [],
      activeMembersToday: 0,
      totalMembers: 0,
    };
  }

  const [
    { data: drops },
    { data: reactions },
    { data: comments },
    { data: profiles },
    { data: agentRuns },
  ] = await Promise.all([
    supabase
      .from("drops")
      .select("*")
      .order("created_at", { ascending: false })
      .limit(100),
    supabase.from("reactions").select("*"),
    supabase.from("comments").select("id, drop_id, created_at"),
    supabase.from("profiles").select("*"),
    supabase
      .from("agent_runs")
      .select("*")
      .order("started_at", { ascending: false })
      .limit(20),
  ]);

  const dropList = (drops as Drop[] | null) ?? [];
  const reactionList = (reactions as Reaction[] | null) ?? [];
  const commentList =
    (comments as Array<{ id: string; drop_id: string; created_at: string }> | null) ??
    [];

  const commentCounts = new Map<string, number>();
  for (const row of commentList) {
    commentCounts.set(row.drop_id, (commentCounts.get(row.drop_id) ?? 0) + 1);
  }

  const hydrated = dropList.map((drop) =>
    hydrateDrop(
      drop,
      (profiles as Profile[] | null) ?? [],
      reactionList,
      commentCounts,
      null
    )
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

  const activity = await getActivityFeed();

  return {
    demoMode: false,
    agentRuns: runs,
    dailyTokensUsed,
    dailyTokenLimit,
    totalStoriesCrawledToday,
    drafts: hydrated
      .filter((d) => d.status === "draft" && d.source !== "friend")
      .sort((a, b) => b.ai_priority_score - a.ai_priority_score),
    friendSubmissions: hydrated.filter(
      (d) => d.status === "draft" && d.source === "friend"
    ),
    scheduledDrops: hydrated.filter((d) => d.status === "scheduled"),
    publishedDrops: hydrated.filter((d) => d.status === "published"),
    weeklyActivity: buildWeeklyActivity(dropList, commentList, reactionList),
    recentActivity: activity.events.slice(0, 8),
    activeMembersToday: activity.activeMembersToday,
    totalMembers: activity.totalMembers,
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
): Promise<Drop | null> {
  const supabase = createServiceSupabaseClient();
  if (!supabase) return null;

  const updatePayload: Record<string, unknown> = { ...patch };
  if (patch.status === "published") {
    updatePayload.published_at = new Date().toISOString();
  }

  const { data } = await supabase
    .from("drops")
    .update(updatePayload)
    .eq("id", dropId)
    .select("*")
    .maybeSingle();

  return (data as Drop | null) ?? null;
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
