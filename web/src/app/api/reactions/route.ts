import { NextResponse } from "next/server";

import { notifyAdminByEmail } from "@/lib/notifications/admin-email";
import { isNegativeReaction, REACTION_METADATA } from "@/lib/reactions";
import { toggleReaction } from "@/lib/services/community-service";
import { getDropDetail } from "@/lib/services/drops-service";
import { getActiveProfile } from "@/lib/session";
import { REACTION_EMOJIS, type ReactionEmoji } from "@/types/database";

export async function POST(request: Request) {
  try {
    const body = (await request.json()) as {
      dropId?: string;
      emoji?: ReactionEmoji;
    };

    if (!body.dropId || !body.emoji || !REACTION_EMOJIS.includes(body.emoji)) {
      return NextResponse.json(
        { error: "Valid dropId and emoji are required." },
        { status: 400 }
      );
    }

    const profile = await getActiveProfile();
    const reactions = await toggleReaction(
      body.dropId,
      profile?.id ?? null,
      body.emoji
    );

    const toggled = reactions.find((r) => r.emoji === body.emoji);
    if (toggled?.reactedByMe && !isNegativeReaction(body.emoji)) {
      const meta = REACTION_METADATA[body.emoji];
      void (async () => {
        const detail = await getDropDetail(body.dropId!, profile?.id ?? null).catch(() => null);
        await notifyAdminByEmail({
          kind: "reaction",
          actorName: profile?.display_name || "Community Member",
          actorEmail: profile?.email ?? null,
          headline: detail?.drop.title || "Daily Drop Reaction",
          details: `Marked "${meta.label}" (${body.emoji}) on "${detail?.drop.title || "a short"}".`,
          sourceUrl: detail?.drop.url ?? null,
          actionPath: `/drop/${body.dropId}`,
        });
      })();
    }

    return NextResponse.json({ reactions });
  } catch (error) {
    if (error instanceof Error && error.message === "AUTH_REQUIRED") {
      return NextResponse.json(
        { error: "Sign in to react to drops." },
        { status: 401 }
      );
    }
    return NextResponse.json(
      { error: "Failed to toggle reaction." },
      { status: 500 }
    );
  }
}
