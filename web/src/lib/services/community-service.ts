import { buildReactionSummary } from "@/lib/services/drop-hydrator";
import {
  createServerSupabaseClient,
  createServiceSupabaseClient,
} from "@/lib/supabase/server";
import type {
  CommentWithProfile,
  Drop,
  Profile,
  Reaction,
  ReactionEmoji,
  ReactionSummary,
} from "@/types/database";

/** Silently removes raw manual @mention handles so tags only come from real Reply targets. */
function stripManualMentions(raw: string): string {
  return raw
    .replace(/(^|\s)@[\w.-]{1,40}\b/g, "$1")
    .replace(/\s+/g, " ")
    .trim();
}

export async function toggleReaction(
  dropId: string,
  userId: string | null,
  emoji: ReactionEmoji
): Promise<ReactionSummary[]> {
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
    const { error } = await supabase.from("reactions").insert({
      drop_id: dropId,
      user_id: userId,
      emoji,
    });
    if (error) {
      throw new Error(error.message);
    }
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

interface RawCommentRow {
  id: string;
  drop_id: string;
  user_id: string;
  content: string;
  parent_id?: string | null;
  reply_to_user_id?: string | null;
  reply_to_name?: string | null;
  created_at: string;
}

export async function getDropCommentsPage(
  dropId: string,
  currentUserId: string | null = null,
  options: { limit?: number; offset?: number } = {}
): Promise<{
  comments: CommentWithProfile[];
  hasMore: boolean;
  nextOffset: number;
  totalCount: number;
}> {
  const limit = Math.max(1, Math.min(30, options.limit ?? 12));
  const offset = Math.max(0, options.offset ?? 0);
  const supabase =
    createServiceSupabaseClient() ?? (await createServerSupabaseClient());

  if (!supabase) {
    return { comments: [], hasMore: false, nextOffset: offset, totalCount: 0 };
  }

  const { data: rawRows, count } = await supabase
    .from("comments")
    .select("*", { count: "exact" })
    .eq("drop_id", dropId)
    .order("created_at", { ascending: true })
    .range(offset, offset + limit);

  const list = (rawRows as RawCommentRow[] | null) ?? [];
  const hasMore = list.length > limit;
  const pageRows = hasMore ? list.slice(0, limit) : list;

  if (pageRows.length === 0) {
    return {
      comments: [],
      hasMore: false,
      nextOffset: offset,
      totalCount: count ?? 0,
    };
  }

  const commentIds = pageRows.map((c) => c.id);
  const userIds = Array.from(new Set(pageRows.map((c) => c.user_id)));

  const [{ data: profiles }, { data: likes }] = await Promise.all([
    supabase
      .from("profiles")
      .select("id, display_name, avatar_url")
      .in("id", userIds),
    supabase
      .from("comment_likes")
      .select("comment_id, user_id")
      .in("comment_id", commentIds),
  ]);

  const profileMap = new Map(
    ((profiles as Profile[] | null) ?? []).map((p) => [p.id, p])
  );
  const likeCountMap = new Map<string, number>();
  const likedByMeSet = new Set<string>();

  for (const row of (likes as Array<{ comment_id: string; user_id: string }> | null) ?? []) {
    likeCountMap.set(row.comment_id, (likeCountMap.get(row.comment_id) ?? 0) + 1);
    if (currentUserId && row.user_id === currentUserId) {
      likedByMeSet.add(row.comment_id);
    }
  }

  const hydrated: CommentWithProfile[] = pageRows.map((row) => {
    const author = profileMap.get(row.user_id) ?? {
      id: row.user_id,
      display_name: "Member",
      avatar_url: null,
    };
    return {
      id: row.id,
      drop_id: row.drop_id,
      user_id: row.user_id,
      content: row.content,
      parent_id: row.parent_id ?? null,
      reply_to_user_id: row.reply_to_user_id ?? null,
      reply_to_name: row.reply_to_name ?? null,
      like_count: likeCountMap.get(row.id) ?? 0,
      liked_by_me: likedByMeSet.has(row.id),
      created_at: row.created_at,
      profile: {
        id: author.id,
        display_name: author.display_name,
        avatar_url: author.avatar_url,
      },
    };
  });

  return {
    comments: hydrated,
    hasMore,
    nextOffset: offset + hydrated.length,
    totalCount: count ?? hydrated.length,
  };
}

export async function addComment(
  dropId: string,
  userId: string | null,
  content: string,
  parentId?: string | null
): Promise<CommentWithProfile> {
  const cleaned = stripManualMentions(content);
  if (!cleaned) {
    throw new Error("Comment cannot be empty.");
  }

  const supabase = createServiceSupabaseClient();
  if (!supabase || !userId) {
    throw new Error("AUTH_REQUIRED");
  }

  let resolvedParentId: string | null = null;
  let replyToUserId: string | null = null;
  let replyToName: string | null = null;

  if (parentId) {
    const { data: targetComment } = await supabase
      .from("comments")
      .select("id, drop_id, user_id, parent_id")
      .eq("id", parentId)
      .eq("drop_id", dropId)
      .maybeSingle();

    if (targetComment) {
      resolvedParentId = targetComment.parent_id ?? targetComment.id;
      replyToUserId = targetComment.user_id;

      const { data: targetProfile } = await supabase
        .from("profiles")
        .select("display_name")
        .eq("id", targetComment.user_id)
        .maybeSingle();
      replyToName = targetProfile?.display_name ?? "Member";
    }
  }

  const { data: inserted, error } = await supabase
    .from("comments")
    .insert({
      drop_id: dropId,
      user_id: userId,
      content: cleaned,
      parent_id: resolvedParentId,
      reply_to_user_id: replyToUserId,
      reply_to_name: replyToName,
    })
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
    parent_id: inserted.parent_id ?? null,
    reply_to_user_id: inserted.reply_to_user_id ?? null,
    reply_to_name: inserted.reply_to_name ?? null,
    like_count: 0,
    liked_by_me: false,
    created_at: inserted.created_at,
    profile: profile ?? {
      id: userId,
      display_name: "Member",
      avatar_url: null,
    },
  };
}

export async function toggleCommentLike(
  commentId: string,
  userId: string | null
): Promise<{ like_count: number; liked_by_me: boolean }> {
  const supabase = createServiceSupabaseClient();
  if (!supabase || !userId) {
    throw new Error("AUTH_REQUIRED");
  }

  const { data: existing } = await supabase
    .from("comment_likes")
    .select("id")
    .eq("comment_id", commentId)
    .eq("user_id", userId)
    .maybeSingle();

  let likedByMe = false;
  if (existing) {
    await supabase.from("comment_likes").delete().eq("id", existing.id);
    likedByMe = false;
  } else {
    const { error } = await supabase
      .from("comment_likes")
      .insert({ comment_id: commentId, user_id: userId });
    if (error) {
      throw new Error(error.message);
    }
    likedByMe = true;
  }

  const { count } = await supabase
    .from("comment_likes")
    .select("id", { count: "exact", head: true })
    .eq("comment_id", commentId);

  return {
    like_count: count ?? 0,
    liked_by_me: likedByMe,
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
