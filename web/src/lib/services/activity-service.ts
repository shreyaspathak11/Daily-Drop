import { isNegativeReaction, REACTION_METADATA } from "@/lib/reactions";
import {
  createServerSupabaseClient,
  createServiceSupabaseClient,
} from "@/lib/supabase/server";
import type { ActivityEvent, Profile, Reaction } from "@/types/database";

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

  const [
    { data: reactions },
    { data: comments },
    { data: drops },
    { data: profiles },
  ] = await Promise.all([
    supabase
      .from("reactions")
      .select("*")
      .order("created_at", { ascending: false })
      .limit(15),
    supabase
      .from("comments")
      .select("*")
      .order("created_at", { ascending: false })
      .limit(15),
    supabase.from("drops").select("id, title").eq("status", "published"),
    supabase.from("profiles").select("id, display_name, avatar_url"),
  ]);

  const profileList = (profiles as Profile[] | null) ?? [];
  const dropMap = new Map((drops ?? []).map((d) => [d.id, d.title as string]));
  const events: ActivityEvent[] = [];

  for (const r of (reactions as Reaction[] | null) ?? []) {
    if (r.emoji in REACTION_METADATA && isNegativeReaction(r.emoji)) continue;
    const p = profileList.find((item) => item.id === r.user_id);
    const title = dropMap.get(r.drop_id);
    if (!p || !title) continue;
    const label = REACTION_METADATA[r.emoji]?.label;
    events.push({
      id: `reaction-${r.id}`,
      type: "reaction",
      actor_name: p.display_name,
      actor_avatar: p.avatar_url,
      drop_id: r.drop_id,
      drop_title: title,
      detail: label
        ? `marked ${label} (${r.emoji}) on ${title}`
        : `reacted with ${r.emoji} on ${title}`,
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
