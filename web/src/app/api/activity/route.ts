import { NextResponse } from "next/server";

import { getActivityFeed } from "@/lib/services/activity-service";

export async function GET() {
  const activity = await getActivityFeed();
  return NextResponse.json(activity);
}

