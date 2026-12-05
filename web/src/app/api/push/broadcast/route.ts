import { NextResponse, type NextRequest } from "next/server";

import { isAuthorizedAdmin } from "@/lib/auth-guard";
import { listPushSubscriptions } from "@/lib/services/push-subscription-service";
import { sendWebPushBroadcast } from "@/lib/push";

export async function POST(request: NextRequest) {
  if (!(await isAuthorizedAdmin(request))) {
    return NextResponse.json({ error: "Unauthorized" }, { status: 401 });
  }

  const body = (await request.json().catch(() => ({}))) as {
    title?: string;
    body?: string;
    url?: string;
  };

  const subscriptions = await listPushSubscriptions();
  const result = await sendWebPushBroadcast(subscriptions, {
    title: body.title || "Daily Drop 🔥",
    body: body.body || "Fresh AI & tech drops are live now.",
    url: body.url || "/",
  });

  return NextResponse.json({
    totalSubscribers: subscriptions.length,
    ...result,
  });
}

