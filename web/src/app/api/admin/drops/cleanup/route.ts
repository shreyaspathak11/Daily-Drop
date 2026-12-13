import { NextResponse, type NextRequest } from "next/server";

import { isAuthorizedAdmin } from "@/lib/auth-guard";
import { cleanupOldDraftDrops } from "@/lib/services/admin-service";

export async function POST(request: NextRequest) {
  if (!(await isAuthorizedAdmin(request))) {
    return NextResponse.json({ error: "Forbidden" }, { status: 403 });
  }

  const body = (await request.json().catch(() => ({}))) as {
    mode?: "older_than_latest_fetch" | "older_than_48h" | "all_drafts" | "selected_ids";
    cutoffIso?: string | null;
    dropIds?: string[];
  };

  const mode = body.mode || "older_than_latest_fetch";
  const removedCount = await cleanupOldDraftDrops({
    mode,
    cutoffIso: body.cutoffIso ?? null,
    dropIds: body.dropIds,
  });

  return NextResponse.json({
    ok: true,
    removedCount,
    message:
      removedCount > 0
        ? `Archived ${removedCount} draft ${removedCount === 1 ? "story" : "stories"} (kept in DB, never hard-deleted).`
        : "No draft stories matched cleanup.",
  });
}
