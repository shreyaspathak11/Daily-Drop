import { NextResponse } from "next/server";

import { toggleCommentLike } from "@/lib/services/community-service";
import { getActiveProfile } from "@/lib/session";

export async function POST(request: Request) {
  try {
    const body = (await request.json()) as { commentId?: string };
    if (!body.commentId) {
      return NextResponse.json(
        { error: "commentId is required." },
        { status: 400 }
      );
    }

    const profile = await getActiveProfile();
    const result = await toggleCommentLike(body.commentId, profile?.id ?? null);
    return NextResponse.json(result);
  } catch (error) {
    if (error instanceof Error && error.message === "AUTH_REQUIRED") {
      return NextResponse.json(
        { error: "Sign in to like comments." },
        { status: 401 }
      );
    }
    return NextResponse.json(
      { error: "Failed to toggle comment like." },
      { status: 500 }
    );
  }
}
