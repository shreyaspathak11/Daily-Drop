import { isNegativeReaction, REACTION_METADATA } from "@/lib/reactions";
import {
  createServerSupabaseClient,
  createServiceSupabaseClient,
} from "@/lib/supabase/server";
import type { ActivityEvent, Reaction } from "@/types/database";

export async function getActivityFeed(): Promise<{
  events: ActivityEvent[];
  activeMembersToday: number;
  totalMembers: number;
}> {
  const supabase =
    createServiceSupabaseClient() ?? (await createServerSupabaseClient());
  if (!supabase) {
    return { events: [], activeMembersToday: 0, totalMembers: 0 };
  }

  const [{ data: reactions }, { data: comments }, { data: drops }] =
    await Promise.all([
      supabase
        .from("reactions")
        .select("id, drop_id, emoji, created_at")
        .order("created_at", { ascending: false })
        .limit(20),
      supabase
        .from("comments")
        .select("id, drop_id, content, created_at")
        .order("created_at", { ascending: false })
        .limit(15),
      supabase.from("drops").select("id, title").eq("status", "published"),
    ]);

  const dropMap = new Map((drops ?? []).map((d) => [d.id, d.title as string]));
  const events: ActivityEvent[] = [];

  for (const r of (reactions as Reaction[] | null) ?? []) {
    if (r.emoji in REACTION_METADATA && isNegativeReaction(r.emoji)) continue;
    const title = dropMap.get(r.drop_id);
    if (!title) continue;
    events.push({
      id: `reaction-${r.id}`,
      type: "reaction",
      actor_name: "Someone",
      actor_avatar: null,
      drop_id: r.drop_id,
      drop_title: title,
      detail: `liked "${title}"`,
      emoji: r.emoji,
      created_at: r.created_at,
    });
  }

  for (const c of comments ?? []) {
    const title = dropMap.get(c.drop_id);
    if (!title) continue;
    events.push({
      id: `comment-${c.id}`,
      type: "comment",
      actor_name: "Someone",
      actor_avatar: null,
      drop_id: c.drop_id,
      drop_title: title,
      detail: `commented on "${title}"`,
      created_at: c.created_at,
    });
  }

  events.sort(
    (a, b) => new Date(b.created_at).getTime() - new Date(a.created_at).getTime()
  );

  return {
    events: events.slice(0, 20),
    activeMembersToday: 0,
    totalMembers: 0,
  };
}
