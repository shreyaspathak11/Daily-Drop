import { NextResponse, type NextRequest } from "next/server";

import {
  addComment,
  getDropCommentsPage,
} from "@/lib/services/community-service";
import { getActiveProfile } from "@/lib/session";

export async function GET(request: NextRequest) {
  const { searchParams } = new URL(request.url);
  const dropId = searchParams.get("dropId")?.trim();
  if (!dropId) {
    return NextResponse.json(
      { error: "dropId is required." },
      { status: 400 }
    );
  }

  const rawLimit = Number(searchParams.get("limit") || "12");
  const rawOffset = Number(searchParams.get("offset") || "0");
  const limit = Number.isFinite(rawLimit) ? rawLimit : 12;
  const offset = Number.isFinite(rawOffset) ? rawOffset : 0;

  const profile = await getActiveProfile();
  const page = await getDropCommentsPage(dropId, profile?.id ?? null, {
    limit,
    offset,
  });

  return NextResponse.json(page);
}

export async function POST(request: Request) {
  try {
    const body = (await request.json()) as {
      dropId?: string;
      content?: string;
      parentId?: string | null;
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
      body.content,
      body.parentId ?? null
    );

    return NextResponse.json({ comment }, { status: 201 });
  } catch (error) {
    if (error instanceof Error && error.message === "AUTH_REQUIRED") {
      return NextResponse.json(
        { error: "Sign in to post a comment." },
        { status: 401 }
      );
    }
    return NextResponse.json(
      {
        error:
          error instanceof Error ? error.message : "Failed to post comment.",
      },
      { status: 400 }
    );
  }
}
