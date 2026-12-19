import { compareByDayAndPriority } from "@/lib/priority";
import { hydrateDrop } from "@/lib/services/drop-hydrator";
import {
  createServerSupabaseClient,
  createServiceSupabaseClient,
} from "@/lib/supabase/server";
import type {
  CommentWithProfile,
  Drop,
  DropSource,
  DropWithMeta,
  Profile,
  Reaction,
} from "@/types/database";

async function hydrateDropList(
  supabase: NonNullable<ReturnType<typeof createServiceSupabaseClient>>,
  dropList: Drop[],
  currentUserId: string | null
): Promise<DropWithMeta[]> {
  if (dropList.length === 0) return [];

  const dropIds = dropList.map((d) => d.id);
  const submitterIds = Array.from(
    new Set(
      dropList
        .map((d) => d.submitted_by)
        .filter((id): id is string => Boolean(id))
    )
  );

  const [{ data: reactions }, { data: comments }, profilesResult] =
    await Promise.all([
      supabase.from("reactions").select("*").in("drop_id", dropIds),
      supabase.from("comments").select("id, drop_id").in("drop_id", dropIds),
      submitterIds.length > 0
        ? supabase
            .from("profiles")
            .select("id, display_name, avatar_url")
            .in("id", submitterIds)
        : Promise.resolve({ data: [] as Profile[] }),
    ]);

  const commentCounts = new Map<string, number>();
  for (const row of comments ?? []) {
    commentCounts.set(row.drop_id, (commentCounts.get(row.drop_id) ?? 0) + 1);
  }

  return dropList
    .map((drop) =>
      hydrateDrop(
        drop,
        (profilesResult.data as Profile[] | null) ?? [],
        (reactions as Reaction[] | null) ?? [],
        commentCounts,
        currentUserId
      )
    )
    .sort(compareByDayAndPriority);
}

export async function getPublishedDrops(
  currentUserId: string | null = null,
  limit = 8,
  offset = 0,
  source?: DropSource
): Promise<DropWithMeta[]> {
  const safeOffset = Math.max(0, offset);
  const safeLimit = Math.max(1, Math.min(50, limit));
  const supabase =
    createServiceSupabaseClient() ?? (await createServerSupabaseClient());
  if (!supabase) return [];

  let query = supabase.from("drops").select("*").eq("status", "published");
  if (source) {
    query = query.eq("source", source);
  }

  const { data: drops } = await query
    .order("published_at", { ascending: false, nullsFirst: false })
    .order("created_at", { ascending: false })
    .range(safeOffset, safeOffset + safeLimit - 1);

  return hydrateDropList(supabase, (drops as Drop[] | null) ?? [], currentUserId);
}

export async function getPublishedDropsPage(
  currentUserId: string | null = null,
  options: { limit?: number; offset?: number; source?: DropSource } = {}
): Promise<{ drops: DropWithMeta[]; hasMore: boolean; nextOffset: number }> {
  const limit = Math.max(1, Math.min(20, options.limit ?? 8));
  const offset = Math.max(0, options.offset ?? 0);
  const supabase =
    createServiceSupabaseClient() ?? (await createServerSupabaseClient());
  if (!supabase) {
    return { drops: [], hasMore: false, nextOffset: offset };
  }

  let query = supabase.from("drops").select("*").eq("status", "published");
  if (options.source) {
    query = query.eq("source", options.source);
  }

  // Fetch limit + 1 raw rows ordered deterministically by SQL first, then slice
  // strictly to `limit` BEFORE applying per-day priority sorting so the probe row
  // can never jump across page boundaries and cause skipped/duplicate posts.
  const { data: rawDrops } = await query
    .order("published_at", { ascending: false, nullsFirst: false })
    .order("created_at", { ascending: false })
    .range(offset, offset + limit);

  const dropList = (rawDrops as Drop[] | null) ?? [];
  const hasMore = dropList.length > limit;
  const pageRaw = hasMore ? dropList.slice(0, limit) : dropList;
  const pageDrops = await hydrateDropList(supabase, pageRaw, currentUserId);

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
  const supabase =
    createServiceSupabaseClient() ?? (await createServerSupabaseClient());
  if (!supabase) return null;

  const { data: drop } = await supabase
    .from("drops")
    .select("*")
    .eq("id", dropId)
    .maybeSingle();

  if (!drop) return null;

  // Fire view increment in parallel with reactions/comments instead of blocking sequentially
  const [, { data: reactions }, { data: comments }] = await Promise.all([
    supabase.rpc("increment_drop_view", { target_drop_id: dropId }),
    supabase.from("reactions").select("*").eq("drop_id", dropId),
    supabase
      .from("comments")
      .select("*")
      .eq("drop_id", dropId)
      .order("created_at", { ascending: true }),
  ]);

  const neededProfileIds = Array.from(
    new Set(
      [
        (drop as Drop).submitted_by,
        ...((comments ?? []).map((c) => c.user_id) as string[]),
      ].filter((id): id is string => Boolean(id))
    )
  );

  const profilesResult =
    neededProfileIds.length > 0
      ? await supabase
          .from("profiles")
          .select("id, display_name, avatar_url")
          .in("id", neededProfileIds)
      : { data: [] as Profile[] };

  const profileList = (profilesResult.data as Profile[] | null) ?? [];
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
      parent_id: c.parent_id ?? null,
      reply_to_user_id: c.reply_to_user_id ?? null,
      reply_to_name: c.reply_to_name ?? null,
      like_count: 0,
      liked_by_me: false,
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
