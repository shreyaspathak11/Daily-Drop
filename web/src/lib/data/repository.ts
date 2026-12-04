import crypto from "crypto";

import { ensureLiveNewsPopulated } from "@/lib/data/live-news-sync";
import {
  DEFAULT_ADMIN_ID,
  getLocalStore,
  hydrateComment,
  saveLocalStore,
} from "@/lib/data/local-store";
import { isSupabaseSchemaReady } from "@/lib/data/supabase-profile-sync";
import { getAdminApiKey, getAgentServiceUrl } from "@/lib/supabase/config";
import {
  createServerSupabaseClient,
  createServiceSupabaseClient,
} from "@/lib/supabase/server";
import {
  REACTION_EMOJIS,
  type ActivityEvent,
  type AdminOverviewData,
  type AgentRun,
  type CommentWithProfile,
  type Drop,
  type DropSource,
  type DropStatus,
  type DropWithMeta,
  type Profile,
  type PushSubscriptionRecord,
  type Reaction,
  type ReactionEmoji,
  type ReactionSummary,
  type WeeklyActivityPoint,
} from "@/types/database";

function buildReactionSummary(
  dropId: string,
  reactions: Reaction[],
  currentUserId: string | null
): ReactionSummary[] {
  const dropReactions = reactions.filter((r) => r.drop_id === dropId);
  return REACTION_EMOJIS.map((emoji) => {
    const matches = dropReactions.filter((r) => r.emoji === emoji);
    return {
      emoji,
      count: matches.length,
      reactedByMe: currentUserId
        ? matches.some((r) => r.user_id === currentUserId)
        : false,
    };
  });
}

function hydrateDrop(
  drop: Drop,
  profiles: Profile[],
  reactions: Reaction[],
  commentCounts: Map<string, number>,
  currentUserId: string | null
): DropWithMeta {
  const submitterProfile = drop.submitted_by
    ? profiles.find((p) => p.id === drop.submitted_by) ?? null
    : null;

  return {
    ...drop,
    summary_bullets: Array.isArray(drop.summary_bullets)
      ? drop.summary_bullets.map(String)
      : [],
    tags: Array.isArray(drop.tags) ? drop.tags.map(String) : [],
    submitter: submitterProfile
      ? {
          id: submitterProfile.id,
          display_name: submitterProfile.display_name,
          avatar_url: submitterProfile.avatar_url,
        }
      : null,
    reactions: buildReactionSummary(drop.id, reactions, currentUserId),
    comment_count: commentCounts.get(drop.id) ?? 0,
  };
}

function buildRealWeeklyActivity(
  drops: Drop[],
  comments: Array<{ created_at: string }>,
  reactions: Array<{ created_at: string }>
): WeeklyActivityPoint[] {
  const days: WeeklyActivityPoint[] = [];
  const today = new Date();

  for (let offset = 6; offset >= 0; offset -= 1) {
    const date = new Date(today);
    date.setDate(today.getDate() - offset);
    const key = date.toISOString().slice(0, 10);
    const label =
      offset === 0
        ? "Today"
        : date.toLocaleDateString("en-US", { month: "short", day: "numeric" });

    const dayComments = comments.filter(
      (c) => c.created_at.slice(0, 10) === key
    ).length;
    const dayReactions = reactions.filter(
      (r) => r.created_at.slice(0, 10) === key
    ).length;
    const dayDrops = drops.filter(
      (d) => (d.published_at ?? d.created_at).slice(0, 10) === key
    );
    const dayViews = dayDrops.reduce((sum, d) => sum + (d.view_count || 0), 0);

    days.push({
      label,
      views: dayViews,
      comments: dayComments,
      reactions: dayReactions,
    });
  }

  return days;
}

let supabaseBootstrapInFlight: Promise<void> | null = null;

async function ensureSupabaseLiveNewsPopulated(): Promise<void> {
  const supabase = createServiceSupabaseClient();
  if (!supabase) return;

  const { count } = await supabase
    .from("drops")
    .select("id", { count: "exact", head: true });

  if ((count ?? 0) > 0) return;

  if (!supabaseBootstrapInFlight) {
    supabaseBootstrapInFlight = (async () => {
      try {
        const controller = new AbortController();
        const timeout = setTimeout(() => controller.abort(), 50000);
        await fetch(`${getAgentServiceUrl()}/agents/fetch-live`, {
          method: "POST",
          signal: controller.signal,
          headers: {
            "Content-Type": "application/json",
            "X-ADMIN-API-KEY": getAdminApiKey(),
          },
          body: JSON.stringify({ agent: "all", limit_per_source: 4 }),
        });
        clearTimeout(timeout);

        const { data: drafts } = await supabase
          .from("drops")
          .select("id, source, ai_priority_score")
          .eq("status", "draft")
          .order("ai_priority_score", { ascending: false })
          .limit(30);

        if (drafts && drafts.length > 0) {
          const picked: string[] = [];
          for (const src of ["anthropic", "rss", "reddit", "hackernews", "github", "arxiv"]) {
            const match = drafts.find((d) => d.source === src && !picked.includes(d.id));
            if (match && picked.length < 8) picked.push(match.id);
          }
          for (const d of drafts) {
            if (picked.length >= 8) break;
            if (!picked.includes(d.id)) picked.push(d.id);
          }

          if (picked.length > 0) {
            await supabase
              .from("drops")
              .update({ status: "published", published_at: new Date().toISOString() })
              .in("id", picked);
          }

          const toSchedule = drafts
            .filter((d) => !picked.includes(d.id))
            .slice(0, 2)
            .map((d) => d.id);
          if (toSchedule.length > 0) {
            await supabase
              .from("drops")
              .update({ status: "scheduled" })
              .in("id", toSchedule);
          }
        }
      } catch {
        // Best effort bootstrap
      }
    })().finally(() => {
      supabaseBootstrapInFlight = null;
    });
  }

  await supabaseBootstrapInFlight;
}

export async function getPublishedDrops(
  currentUserId: string | null = null,
  limit = 5,
  offset = 0,
  source?: DropSource
): Promise<DropWithMeta[]> {
  const safeOffset = Math.max(0, offset);
  const safeLimit = Math.max(1, Math.min(50, limit));

  if (!(await isSupabaseSchemaReady())) {
    await ensureLiveNewsPopulated();
    const store = getLocalStore();
    const commentCounts = new Map<string, number>();
    for (const c of store.comments) {
      commentCounts.set(c.drop_id, (commentCounts.get(c.drop_id) ?? 0) + 1);
    }

    return store.drops
      .filter((d) => d.status === "published" && (!source || d.source === source))
      .sort(
        (a, b) =>
          new Date(b.published_at ?? b.created_at).getTime() -
          new Date(a.published_at ?? a.created_at).getTime()
      )
      .slice(safeOffset, safeOffset + safeLimit)
      .map((drop) =>
        hydrateDrop(drop, store.profiles, store.reactions, commentCounts, currentUserId)
      );
  }

  await ensureSupabaseLiveNewsPopulated();
  const supabase = createServiceSupabaseClient() ?? (await createServerSupabaseClient());
  if (!supabase) return [];

  let query = supabase
    .from("drops")
    .select("*")
    .eq("status", "published");

  if (source) {
    query = query.eq("source", source);
  }

  const { data: drops } = await query
    .order("published_at", { ascending: false, nullsFirst: false })
    .order("created_at", { ascending: false })
    .range(safeOffset, safeOffset + safeLimit - 1);

  const dropList = (drops as Drop[] | null) ?? [];
  if (dropList.length === 0) return [];

  const dropIds = dropList.map((d) => d.id);
  const [{ data: reactions }, { data: comments }, { data: profiles }] =
    await Promise.all([
      supabase.from("reactions").select("*").in("drop_id", dropIds),
      supabase.from("comments").select("id, drop_id").in("drop_id", dropIds),
      supabase.from("profiles").select("*"),
    ]);

  const commentCounts = new Map<string, number>();
  for (const row of comments ?? []) {
    commentCounts.set(row.drop_id, (commentCounts.get(row.drop_id) ?? 0) + 1);
  }

  return dropList.map((drop) =>
    hydrateDrop(
      drop,
      (profiles as Profile[] | null) ?? [],
      (reactions as Reaction[] | null) ?? [],
      commentCounts,
      currentUserId
    )
  );
}

export async function getPublishedDropsPage(
  currentUserId: string | null = null,
  options: { limit?: number; offset?: number; source?: DropSource } = {}
): Promise<{ drops: DropWithMeta[]; hasMore: boolean; nextOffset: number }> {
  const limit = Math.max(1, Math.min(20, options.limit ?? 5));
  const offset = Math.max(0, options.offset ?? 0);
  const rows = await getPublishedDrops(currentUserId, limit + 1, offset, options.source);
  const hasMore = rows.length > limit;
  const pageDrops = hasMore ? rows.slice(0, limit) : rows;
  return {
    drops: pageDrops,
    hasMore,
    nextOffset: offset + pageDrops.length,
  };
}

export async function getDropDetail(
  dropId: string,
  currentUserId: string | null = null
): Promise<{ drop: DropWithMeta; comments: CommentWithProfile[] } | null> {
  if (!(await isSupabaseSchemaReady())) {
    await ensureLiveNewsPopulated();
    const store = getLocalStore();
    const drop = store.drops.find((d) => d.id === dropId);
    if (!drop) return null;

    drop.view_count += 1;
    saveLocalStore(store);

    const dropComments = store.comments
      .filter((c) => c.drop_id === dropId)
      .sort(
        (a, b) =>
          new Date(a.created_at).getTime() - new Date(b.created_at).getTime()
      )
      .map((c) => hydrateComment(c, store.profiles));

    const counts = new Map<string, number>([[dropId, dropComments.length]]);
    return {
      drop: hydrateDrop(drop, store.profiles, store.reactions, counts, currentUserId),
      comments: dropComments,
    };
  }

  const supabase = createServiceSupabaseClient() ?? (await createServerSupabaseClient());
  if (!supabase) return null;

  const { data: drop } = await supabase
    .from("drops")
    .select("*")
    .eq("id", dropId)
    .maybeSingle();

  if (!drop) return null;

  await supabase.rpc("increment_drop_view", { target_drop_id: dropId });

  const [{ data: reactions }, { data: comments }, { data: profiles }] =
    await Promise.all([
      supabase.from("reactions").select("*").eq("drop_id", dropId),
      supabase
        .from("comments")
        .select("*")
        .eq("drop_id", dropId)
        .order("created_at", { ascending: true }),
      supabase.from("profiles").select("*"),
    ]);

  const profileList = (profiles as Profile[] | null) ?? [];
  const hydratedComments: CommentWithProfile[] = (comments ?? []).map((c) => {
    const profile = profileList.find((p) => p.id === c.user_id) ?? {
      id: c.user_id,
      display_name: "Engineer",
      avatar_url: null,
    };
    return {
      id: c.id,
      drop_id: c.drop_id,
      user_id: c.user_id,
      content: c.content,
      created_at: c.created_at,
      profile: {
        id: profile.id,
        display_name: profile.display_name,
        avatar_url: profile.avatar_url,
      },
    };
  });

  const counts = new Map<string, number>([[dropId, hydratedComments.length]]);
  return {
    drop: hydrateDrop(
      drop as Drop,
      profileList,
      (reactions as Reaction[] | null) ?? [],
      counts,
      currentUserId
    ),
    comments: hydratedComments,
  };
}

export async function toggleReaction(
  dropId: string,
  userId: string | null,
  emoji: ReactionEmoji
): Promise<ReactionSummary[]> {
  if (!(await isSupabaseSchemaReady())) {
    if (!userId) {
      throw new Error("AUTH_REQUIRED");
    }
    const store = getLocalStore();
    const existingIndex = store.reactions.findIndex(
      (r) => r.drop_id === dropId && r.user_id === userId && r.emoji === emoji
    );

    if (existingIndex >= 0) {
      store.reactions.splice(existingIndex, 1);
    } else {
      store.reactions.push({
        id: crypto.randomUUID(),
        drop_id: dropId,
        user_id: userId,
        emoji,
        created_at: new Date().toISOString(),
      });
    }

    saveLocalStore(store);
    return buildReactionSummary(dropId, store.reactions, userId);
  }

  const supabase = createServiceSupabaseClient();
  if (!supabase || !userId) {
    throw new Error("AUTH_REQUIRED");
  }

  const { data: existing } = await supabase
    .from("reactions")
    .select("id")
    .eq("drop_id", dropId)
    .eq("user_id", userId)
    .eq("emoji", emoji)
    .maybeSingle();

  if (existing) {
    await supabase.from("reactions").delete().eq("id", existing.id);
  } else {
    await supabase.from("reactions").insert({
      drop_id: dropId,
      user_id: userId,
      emoji,
    });
  }

  const { data: updated } = await supabase
    .from("reactions")
    .select("*")
    .eq("drop_id", dropId);

  return buildReactionSummary(
    dropId,
    (updated as Reaction[] | null) ?? [],
    userId
  );
}

export async function addComment(
  dropId: string,
  userId: string | null,
  content: string
): Promise<CommentWithProfile> {
  const cleaned = content.trim();
  if (!cleaned) {
    throw new Error("Comment cannot be empty.");
  }

  if (!(await isSupabaseSchemaReady())) {
    if (!userId) {
      throw new Error("AUTH_REQUIRED");
    }
    const store = getLocalStore();
    const created = {
      id: crypto.randomUUID(),
      drop_id: dropId,
      user_id: userId,
      content: cleaned,
      created_at: new Date().toISOString(),
    };
    store.comments.push(created);
    saveLocalStore(store);
    return hydrateComment(created, store.profiles);
  }

  const supabase = createServiceSupabaseClient();
  if (!supabase || !userId) {
    throw new Error("AUTH_REQUIRED");
  }

  const { data: inserted, error } = await supabase
    .from("comments")
    .insert({ drop_id: dropId, user_id: userId, content: cleaned })
    .select("*")
    .single();

  if (error || !inserted) {
    throw new Error(error?.message || "Failed to post comment.");
  }

  const { data: profile } = await supabase
    .from("profiles")
    .select("id, display_name, avatar_url")
    .eq("id", userId)
    .maybeSingle();

  return {
    id: inserted.id,
    drop_id: inserted.drop_id,
    user_id: inserted.user_id,
    content: inserted.content,
    created_at: inserted.created_at,
    profile: profile ?? {
      id: userId,
      display_name: "Engineer",
      avatar_url: null,
    },
  };
}

export async function createFriendSubmission(input: {
  url: string;
  title: string;
  squadNote: string;
  notifyInstantly: boolean;
  ogImageUrl: string | null;
  tags: string[];
  summaryBullets: string[];
  aiPriorityScore: number;
  userId: string | null;
}): Promise<Drop> {
  if (!(await isSupabaseSchemaReady())) {
    if (!input.userId) {
      throw new Error("AUTH_REQUIRED");
    }
    const store = getLocalStore();
    const normalized = input.url.replace(/\/$/, "");
    const existing = store.drops.find(
      (d) => d.url.replace(/\/$/, "") === normalized
    );
    if (existing) {
      return existing;
    }

    const newDrop: Drop = {
      id: crypto.randomUUID(),
      title: input.title,
      url: normalized,
      source: "friend",
      tags: input.tags.length ? input.tags : ["COMMUNITY"],
      summary_bullets: input.summaryBullets.length
        ? input.summaryBullets
        : ["Submitted by community member — ready for admin review."],
      ai_priority_score: input.aiPriorityScore,
      status: "draft",
      submitted_by: input.userId,
      squad_note: input.squadNote || null,
      og_image_url: input.ogImageUrl,
      notify_instantly: input.notifyInstantly,
      view_count: 0,
      published_at: null,
      created_at: new Date().toISOString(),
    };
    store.drops.unshift(newDrop);
    saveLocalStore(store);
    return newDrop;
  }

  const supabase = createServiceSupabaseClient();
  if (!supabase || !input.userId) {
    throw new Error("AUTH_REQUIRED");
  }

  const { data, error } = await supabase
    .from("drops")
    .insert({
      title: input.title,
      url: input.url.replace(/\/$/, ""),
      source: "friend",
      tags: input.tags.length ? input.tags : ["COMMUNITY"],
      summary_bullets: input.summaryBullets,
      ai_priority_score: input.aiPriorityScore,
      status: "draft",
      submitted_by: input.userId,
      squad_note: input.squadNote || null,
      og_image_url: input.ogImageUrl,
      notify_instantly: input.notifyInstantly,
    })
    .select("*")
    .single();

  if (error || !data) {
    throw new Error(error?.message || "Failed to save submission.");
  }

  return data as Drop;
}

export async function getActivityFeed(): Promise<{
  events: ActivityEvent[];
  activeMembersToday: number;
  totalMembers: number;
}> {
  if (!(await isSupabaseSchemaReady())) {
    await ensureLiveNewsPopulated();
    const store = getLocalStore();
    const events: ActivityEvent[] = [];

    for (const reaction of store.reactions) {
      const profile = store.profiles.find((p) => p.id === reaction.user_id);
      const drop = store.drops.find((d) => d.id === reaction.drop_id);
      if (!profile || !drop) continue;
      events.push({
        id: `reaction-${reaction.id}`,
        type: "reaction",
        actor_name: profile.display_name,
        actor_avatar: profile.avatar_url,
        drop_id: drop.id,
        drop_title: drop.title,
        detail: `reacted with ${reaction.emoji} on ${drop.title}`,
        emoji: reaction.emoji,
        created_at: reaction.created_at,
      });
    }

    for (const comment of store.comments) {
      const profile = store.profiles.find((p) => p.id === comment.user_id);
      const drop = store.drops.find((d) => d.id === comment.drop_id);
      if (!profile || !drop) continue;
      events.push({
        id: `comment-${comment.id}`,
        type: "comment",
        actor_name: profile.display_name,
        actor_avatar: profile.avatar_url,
        drop_id: drop.id,
        drop_title: drop.title,
        detail: `commented on ${drop.title}: "${comment.content.slice(0, 70)}"`,
        created_at: comment.created_at,
      });
    }

    for (const sub of store.drops.filter((d) => d.source === "friend")) {
      const profile = store.profiles.find((p) => p.id === sub.submitted_by);
      events.push({
        id: `submission-${sub.id}`,
        type: "submission",
        actor_name: profile?.display_name ?? "Community Dev",
        actor_avatar: profile?.avatar_url ?? null,
        drop_id: sub.id,
        drop_title: sub.title,
        detail: `submitted "${sub.title}" to the queue`,
        created_at: sub.created_at,
      });
    }

    events.sort(
      (a, b) =>
        new Date(b.created_at).getTime() - new Date(a.created_at).getTime()
    );

    const activeIds = new Set([
      ...store.reactions.map((r) => r.user_id),
      ...store.comments.map((c) => c.user_id),
      ...store.drops
        .filter((d) => d.submitted_by)
        .map((d) => d.submitted_by as string),
    ]);

    return {
      events: events.slice(0, 20),
      activeMembersToday: activeIds.size,
      totalMembers: store.profiles.length,
    };
  }

  const supabase = await createServerSupabaseClient();
  if (!supabase) {
    return { events: [], activeMembersToday: 0, totalMembers: 0 };
  }

  const [{ data: reactions }, { data: comments }, { data: drops }, { data: profiles }] =
    await Promise.all([
      supabase.from("reactions").select("*").order("created_at", { ascending: false }).limit(15),
      supabase.from("comments").select("*").order("created_at", { ascending: false }).limit(15),
      supabase.from("drops").select("id, title").eq("status", "published"),
      supabase.from("profiles").select("*"),
    ]);

  const profileList = (profiles as Profile[] | null) ?? [];
  const dropMap = new Map((drops ?? []).map((d) => [d.id, d.title as string]));
  const events: ActivityEvent[] = [];

  for (const r of (reactions as Reaction[] | null) ?? []) {
    const p = profileList.find((item) => item.id === r.user_id);
    const title = dropMap.get(r.drop_id);
    if (!p || !title) continue;
    events.push({
      id: `reaction-${r.id}`,
      type: "reaction",
      actor_name: p.display_name,
      actor_avatar: p.avatar_url,
      drop_id: r.drop_id,
      drop_title: title,
      detail: `reacted with ${r.emoji} on ${title}`,
      emoji: r.emoji,
      created_at: r.created_at,
    });
  }

  for (const c of comments ?? []) {
    const p = profileList.find((item) => item.id === c.user_id);
    const title = dropMap.get(c.drop_id);
    if (!p || !title) continue;
    events.push({
      id: `comment-${c.id}`,
      type: "comment",
      actor_name: p.display_name,
      actor_avatar: p.avatar_url,
      drop_id: c.drop_id,
      drop_title: title,
      detail: `commented on ${title}: "${String(c.content).slice(0, 70)}"`,
      created_at: c.created_at,
    });
  }

  events.sort(
    (a, b) => new Date(b.created_at).getTime() - new Date(a.created_at).getTime()
  );

  const activeIds = new Set([
    ...((reactions as Reaction[] | null) ?? []).map((r) => r.user_id),
    ...(comments ?? []).map((c) => c.user_id as string),
  ]);

  return {
    events: events.slice(0, 20),
    activeMembersToday: activeIds.size,
    totalMembers: profileList.length,
  };
}

export async function getAdminOverview(): Promise<AdminOverviewData> {
  const dailyTokenLimit = Number(process.env.DAILY_TOKEN_LIMIT || 100000);

  if (!(await isSupabaseSchemaReady())) {
    await ensureLiveNewsPopulated();
    const store = getLocalStore();
    const commentCounts = new Map<string, number>();
    for (const c of store.comments) {
      commentCounts.set(c.drop_id, (commentCounts.get(c.drop_id) ?? 0) + 1);
    }

    const hydrated = store.drops.map((d) =>
      hydrateDrop(d, store.profiles, store.reactions, commentCounts, DEFAULT_ADMIN_ID)
    );

    const drafts = hydrated
      .filter((d) => d.status === "draft" && d.source !== "friend")
      .sort((a, b) => b.ai_priority_score - a.ai_priority_score);

    const friendSubmissions = hydrated
      .filter((d) => d.status === "draft" && d.source === "friend")
      .sort(
        (a, b) =>
          new Date(b.created_at).getTime() - new Date(a.created_at).getTime()
      );

    const scheduledDrops = hydrated
      .filter((d) => d.status === "scheduled")
      .sort((a, b) => b.ai_priority_score - a.ai_priority_score);

    const publishedDrops = hydrated
      .filter((d) => d.status === "published")
      .sort(
        (a, b) =>
          new Date(b.published_at ?? b.created_at).getTime() -
          new Date(a.published_at ?? a.created_at).getTime()
      );

    const dailyTokensUsed = store.agentRuns.reduce(
      (sum, run) => sum + (run.tokens_used || 0),
      0
    );
    const totalStoriesCrawledToday = store.agentRuns.reduce(
      (sum, run) => sum + (run.stories_fetched || 0),
      0
    );
    const activity = await getActivityFeed();

    return {
      demoMode: true,
      agentRuns: [...store.agentRuns].sort(
        (a, b) =>
          new Date(b.started_at).getTime() - new Date(a.started_at).getTime()
      ),
      dailyTokensUsed,
      dailyTokenLimit,
      totalStoriesCrawledToday,
      drafts,
      scheduledDrops,
      publishedDrops,
      friendSubmissions,
      weeklyActivity: buildRealWeeklyActivity(
        store.drops,
        store.comments,
        store.reactions
      ),
      recentActivity: activity.events.slice(0, 8),
      activeMembersToday: activity.activeMembersToday,
      totalMembers: activity.totalMembers,
    };
  }

  const supabase = createServiceSupabaseClient() ?? (await createServerSupabaseClient());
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
    supabase.from("drops").select("*").order("created_at", { ascending: false }).limit(100),
    supabase.from("reactions").select("*"),
    supabase.from("comments").select("id, drop_id, created_at"),
    supabase.from("profiles").select("*"),
    supabase.from("agent_runs").select("*").order("started_at", { ascending: false }).limit(20),
  ]);

  const dropList = (drops as Drop[] | null) ?? [];
  const reactionList = (reactions as Reaction[] | null) ?? [];
  const commentList = (comments as Array<{ id: string; drop_id: string; created_at: string }> | null) ?? [];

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
  const dailyTokensUsed = runs.reduce((sum, run) => sum + (run.tokens_used || 0), 0);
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
    friendSubmissions: hydrated.filter((d) => d.status === "draft" && d.source === "friend"),
    scheduledDrops: hydrated.filter((d) => d.status === "scheduled"),
    publishedDrops: hydrated.filter((d) => d.status === "published"),
    weeklyActivity: buildRealWeeklyActivity(dropList, commentList, reactionList),
    recentActivity: activity.events.slice(0, 8),
    activeMembersToday: activity.activeMembersToday,
    totalMembers: activity.totalMembers,
  };
}

export async function getDropByIdAdmin(dropId: string): Promise<Drop | null> {
  if (!(await isSupabaseSchemaReady())) {
    return getLocalStore().drops.find((d) => d.id === dropId) ?? null;
  }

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
  const publishedAt =
    patch.status === "published" ? new Date().toISOString() : undefined;

  if (!(await isSupabaseSchemaReady())) {
    const store = getLocalStore();
    const target = store.drops.find((d) => d.id === dropId);
    if (!target) return null;

    if (patch.title !== undefined) target.title = patch.title;
    if (patch.summary_bullets !== undefined) target.summary_bullets = patch.summary_bullets;
    if (patch.tags !== undefined) target.tags = patch.tags;
    if (patch.ai_priority_score !== undefined) target.ai_priority_score = patch.ai_priority_score;
    if (patch.status !== undefined) target.status = patch.status;
    if (patch.og_image_url !== undefined) target.og_image_url = patch.og_image_url;
    if (publishedAt) target.published_at = publishedAt;
    saveLocalStore(store);
    return target;
  }

  const supabase = createServiceSupabaseClient();
  if (!supabase) return null;

  const updatePayload: Record<string, unknown> = { ...patch };
  if (publishedAt) {
    updatePayload.published_at = publishedAt;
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
  const nowIso = new Date().toISOString();

  if (!(await isSupabaseSchemaReady())) {
    const store = getLocalStore();
    const scheduled = store.drops.filter((d) => d.status === "scheduled");
    for (const drop of scheduled) {
      drop.status = "published";
      drop.published_at = nowIso;
    }
    saveLocalStore(store);
    return scheduled;
  }

  const supabase = createServiceSupabaseClient();
  if (!supabase) return [];

  const { data } = await supabase
    .from("drops")
    .update({ status: "published", published_at: nowIso })
    .eq("status", "scheduled")
    .select("*");

  return (data as Drop[] | null) ?? [];
}

export async function savePushSubscription(input: {
  userId: string | null;
  endpoint: string;
  p256dh: string;
  auth: string;
}): Promise<PushSubscriptionRecord> {
  if (!(await isSupabaseSchemaReady())) {
    const store = getLocalStore();
    const existing = store.pushSubscriptions.find(
      (s) => s.endpoint === input.endpoint
    );
    if (existing) {
      existing.p256dh = input.p256dh;
      existing.auth = input.auth;
      saveLocalStore(store);
      return existing;
    }
    const created: PushSubscriptionRecord = {
      id: crypto.randomUUID(),
      user_id: input.userId,
      endpoint: input.endpoint,
      p256dh: input.p256dh,
      auth: input.auth,
      created_at: new Date().toISOString(),
    };
    store.pushSubscriptions.push(created);
    saveLocalStore(store);
    return created;
  }

  const supabase = createServiceSupabaseClient();
  if (!supabase) {
    throw new Error("Supabase service client unavailable.");
  }

  const { data, error } = await supabase
    .from("push_subscriptions")
    .upsert(
      {
        user_id: input.userId,
        endpoint: input.endpoint,
        p256dh: input.p256dh,
        auth: input.auth,
      },
      { onConflict: "endpoint" }
    )
    .select("*")
    .single();

  if (error || !data) {
    throw new Error(error?.message || "Failed to save push subscription.");
  }

  return data as PushSubscriptionRecord;
}

export async function listPushSubscriptions(): Promise<PushSubscriptionRecord[]> {
  if (!(await isSupabaseSchemaReady())) {
    return getLocalStore().pushSubscriptions;
  }

  const supabase = createServiceSupabaseClient();
  if (!supabase) return [];

  const { data } = await supabase.from("push_subscriptions").select("*");
  return (data as PushSubscriptionRecord[] | null) ?? [];
}
