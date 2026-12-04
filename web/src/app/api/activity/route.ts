import { NextResponse } from "next/server";

import { getActivityFeed } from "@/lib/data/repository";

export async function GET() {
  const activity = await getActivityFeed();
  return NextResponse.json(activity);
}

