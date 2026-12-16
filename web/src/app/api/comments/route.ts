import { NextResponse } from "next/server";

import { addComment } from "@/lib/services/community-service";
import { getActiveProfile } from "@/lib/session";

export async function POST(request: Request) {
  try {
    const body = (await request.json()) as {
      dropId?: string;
      content?: string;
    };

    if (!body.dropId || !body.content?.trim()) {
      return NextResponse.json(
        { error: "dropId and non-empty content are required." },
        { status: 400 }
      );
    }

    const profile = await getActiveProfile();
    const comment = await addComment(
      body.dropId,
      profile?.id ?? null,
      body.content
    );

    return NextResponse.json({ comment }, { status: 201 });
  } catch (error) {
    if (error instanceof Error && error.message === "AUTH_REQUIRED") {
      return NextResponse.json(
        { error: "Sign in to join the squad chat." },
        { status: 401 }
      );
    }
    return NextResponse.json(
      { error: "Failed to post comment." },
      { status: 500 }
    );
  }
}
