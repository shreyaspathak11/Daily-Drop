import { NextResponse } from "next/server";

import { getDropDetail } from "@/lib/services/drops-service";
import { getActiveProfile } from "@/lib/session";

export async function GET(
  _request: Request,
  context: { params: Promise<{ id: string }> }
) {
  const { id } = await context.params;
  const profile = await getActiveProfile();
  const detail = await getDropDetail(id, profile?.id ?? null);

  if (!detail) {
    return NextResponse.json({ error: "Drop not found" }, { status: 404 });
  }

  return NextResponse.json(detail);
}
