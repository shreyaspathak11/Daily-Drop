import type {
  ReactionEmoji,
  ReactionPolarity,
  ReactionSignalType,
  ReactionSummary,
} from "@/types/database";

export interface ReactionMeta {
  emoji: ReactionEmoji;
  signal: ReactionSignalType;
  label: string;
  tooltip: string;
  weight: number;
  polarity: ReactionPolarity;
  showPublicCount: boolean;
}

export const REACTION_METADATA: Record<ReactionEmoji, ReactionMeta> = {
  "👍": {
    emoji: "👍",
    signal: "useful",
    label: "Useful",
    tooltip: "Useful — show more like this",
    weight: 1.0,
    polarity: "positive",
    showPublicCount: true,
  },
  "💡": {
    emoji: "💡",
    signal: "insightful",
    label: "Insightful",
    tooltip: "Insightful — deep technical value",
    weight: 1.5,
    polarity: "positive",
    showPublicCount: true,
  },
  "⚡": {
    emoji: "⚡",
    signal: "breaking",
    label: "Breaking",
    tooltip: "Breaking — must-know industry news",
    weight: 1.2,
    polarity: "positive",
    showPublicCount: true,
  },
  "👎": {
    emoji: "👎",
    signal: "not_for_me",
    label: "Not for me",
    tooltip: "Not for me — show less like this (private)",
    weight: -1.5,
    polarity: "negative",
    showPublicCount: false,
  },
};

export function isNegativeReaction(emoji: ReactionEmoji): boolean {
  return REACTION_METADATA[emoji].polarity === "negative";
}

export function applyOptimisticReactionToggle(
  reactions: ReactionSummary[],
  emoji: ReactionEmoji
): ReactionSummary[] {
  const target = reactions.find((r) => r.emoji === emoji);
  const turningOn = !(target?.reactedByMe ?? false);
  const targetIsNegative = isNegativeReaction(emoji);

  return reactions.map((r) => {
    const meta = REACTION_METADATA[r.emoji];

    if (r.emoji === emoji) {
      return {
        ...r,
        reactedByMe: turningOn,
        count: meta.showPublicCount
          ? Math.max(0, r.count + (turningOn ? 1 : -1))
          : 0,
      };
    }

    // Mutually exclusive positive vs negative polarity
    if (turningOn && r.reactedByMe && isNegativeReaction(r.emoji) !== targetIsNegative) {
      return {
        ...r,
        reactedByMe: false,
        count: meta.showPublicCount ? Math.max(0, r.count - 1) : 0,
      };
    }

    return r;
  });
}
