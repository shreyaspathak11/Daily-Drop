import { NextResponse, type NextRequest } from "next/server";

import { isAuthorizedAdmin } from "@/lib/auth-guard";
import {
  listPushSubscriptions,
  publishAllScheduledDrops,
} from "@/lib/data/repository";
import { isSupabaseSchemaReady } from "@/lib/data/supabase-profile-sync";
import { sendWebPushBroadcast } from "@/lib/push";
import { getAdminApiKey, getAgentServiceUrl } from "@/lib/supabase/config";

export async function POST(request: NextRequest) {
  if (!(await isAuthorizedAdmin(request))) {
    return NextResponse.json({ error: "Forbidden" }, { status: 403 });
  }

  if (await isSupabaseSchemaReady()) {
    try {
      const response = await fetch(
        `${getAgentServiceUrl()}/drops/publish-scheduled`,
        {
          method: "POST",
          headers: {
            "Content-Type": "application/json",
            "X-ADMIN-API-KEY": getAdminApiKey(),
          },
        }
      );
      if (response.ok) {
        const result = await response.json();
        return NextResponse.json(result);
      }
    } catch {
      // Fall through to direct Supabase publish if agent service is sleeping
    }
  }

  const published = await publishAllScheduledDrops();
  if (published.length > 0) {
    // Best-effort refresh of the backend-merged Top 5 AI audio briefing
    fetch(`${getAgentServiceUrl()}/audio/top-briefing/refresh`, {
      method: "POST",
      headers: {
        "Content-Type": "application/json",
        "X-ADMIN-API-KEY": getAdminApiKey(),
      },
    }).catch(() => undefined);
  }
  const subscriptions = await listPushSubscriptions();
  const pushResult = await sendWebPushBroadcast(subscriptions, {
    title: "Daily Drop 🔥",
    body:
      published.length > 0
        ? `${published.length} new curated tech drops are live.`
        : "Today's Daily Drop feed is live.",
    url: "/",
  });

  return NextResponse.json({
    published_count: published.length,
    drop_ids: published.map((d) => d.id),
    push_notified: pushResult.sent > 0,
    push_summary: pushResult,
  });
}

