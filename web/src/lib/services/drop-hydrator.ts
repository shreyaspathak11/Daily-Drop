import { REACTION_METADATA } from "@/lib/reactions";
import {
  REACTION_EMOJIS,
  type Drop,
  type DropWithMeta,
  type Profile,
  type Reaction,
  type ReactionSummary,
  type WeeklyActivityPoint,
} from "@/types/database";

export function buildReactionSummary(
  dropId: string,
  reactions: Reaction[],
  currentUserId: string | null
): ReactionSummary[] {
  const dropReactions = reactions.filter((r) => r.drop_id === dropId);
  return REACTION_EMOJIS.map((emoji) => {
    const matches = dropReactions.filter((r) => r.emoji === emoji);
    const showPublicCount = REACTION_METADATA[emoji].showPublicCount;
    return {
      emoji,
      count: showPublicCount ? matches.length : 0,
      reactedByMe: currentUserId
        ? matches.some((r) => r.user_id === currentUserId)
        : false,
    };
  });
}

export function hydrateDrop(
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

export function buildWeeklyActivity(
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
