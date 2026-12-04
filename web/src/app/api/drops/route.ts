import { NextResponse } from "next/server";

import { getPublishedDrops } from "@/lib/data/repository";
import { getActiveProfile } from "@/lib/session";

export async function GET() {
  const profile = await getActiveProfile();
  const drops = await getPublishedDrops(profile?.id ?? null, 15);
  return NextResponse.json({ drops });
}
