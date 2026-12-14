import { buildReactionSummary } from "@/lib/services/drop-hydrator";
import { createServiceSupabaseClient } from "@/lib/supabase/server";
import type {
  CommentWithProfile,
  Drop,
  Reaction,
  ReactionEmoji,
  ReactionSummary,
} from "@/types/database";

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

export async function addComment(
  dropId: string,
  userId: string | null,
  content: string
): Promise<CommentWithProfile> {
  const cleaned = content.trim();
  if (!cleaned) {
    throw new Error("Comment cannot be empty.");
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
