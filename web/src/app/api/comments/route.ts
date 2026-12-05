import { NextResponse } from "next/server";

import { addComment } from "@/lib/services/community-service";
import { getDropDetail } from "@/lib/services/drops-service";
import { notifyAdminByEmail } from "@/lib/notifications/admin-email";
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

    void (async () => {
      const detail = await getDropDetail(body.dropId!, profile?.id ?? null).catch(() => null);
      await notifyAdminByEmail({
        kind: "comment",
        actorName: profile?.display_name || comment.profile.display_name,
        actorEmail: profile?.email ?? null,
        headline: detail?.drop.title || "Squad Chat Activity",
        details: comment.content,
        sourceUrl: detail?.drop.url ?? null,
        actionPath: `/drop/${body.dropId}`,
      });
    })();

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
