import { NextResponse, type NextRequest } from "next/server";

import { isAuthorizedAdmin } from "@/lib/auth-guard";
import { sendWebPushBroadcast } from "@/lib/push";
import { updateDropAdmin } from "@/lib/services/admin-service";
import { listPushSubscriptions } from "@/lib/services/push-subscription-service";
import type { DropStatus } from "@/types/database";

export async function PATCH(
  request: NextRequest,
  context: { params: Promise<{ id: string }> }
) {
  if (!(await isAuthorizedAdmin(request))) {
    return NextResponse.json({ error: "Forbidden" }, { status: 403 });
  }

  const { id } = await context.params;
  const body = (await request.json()) as {
    title?: string;
    summary_bullets?: string[];
    tags?: string[];
    ai_priority_score?: number;
    status?: DropStatus;
    og_image_url?: string | null;
  };

  const { drop: updated, error } = await updateDropAdmin(id, body);
  if (error) {
    return NextResponse.json({ error }, { status: 400 });
  }
  if (!updated) {
    return NextResponse.json({ error: "Drop not found" }, { status: 404 });
  }

  if (body.status === "published") {
    const subs = await listPushSubscriptions();
    if (subs.length > 0) {
      await sendWebPushBroadcast(subs, {
        title: "Daily Drop 🔥",
        body: updated.title,
        url: `/drop/${updated.id}`,
      });
    }
  }

  return NextResponse.json({ drop: updated });
}
