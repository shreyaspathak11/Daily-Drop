import { NextResponse } from "next/server";

import { toggleReaction } from "@/lib/services/community-service";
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
