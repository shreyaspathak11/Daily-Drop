import { NextResponse, type NextRequest } from "next/server";

import { isAuthorizedAdmin } from "@/lib/auth-guard";
import { syncLiveNewsIntoLocalStore } from "@/lib/data/live-news-sync";
import { isSupabaseSchemaReady } from "@/lib/data/supabase-profile-sync";
import { getAdminApiKey, getAgentServiceUrl } from "@/lib/supabase/config";
import type { AgentName } from "@/types/database";

export async function POST(request: NextRequest) {
  if (!(await isAuthorizedAdmin(request))) {
    return NextResponse.json({ error: "Forbidden" }, { status: 403 });
  }

  const body = (await request.json().catch(() => ({}))) as {
    agent?: AgentName;
  };
  const agent: AgentName = body.agent || "all";

  if (!(await isSupabaseSchemaReady())) {
    const result = await syncLiveNewsIntoLocalStore({
      agent,
      autoPublishInitial: false,
      limitPerSource: 5,
    });
    return NextResponse.json({
      ok: true,
      ...result,
    });
  }

  try {
    const controller = new AbortController();
    const timeout = setTimeout(() => controller.abort(), 35000);
    const response = await fetch(`${getAgentServiceUrl()}/agents/fetch-live`, {
      method: "POST",
      signal: controller.signal,
      headers: {
        "Content-Type": "application/json",
        "X-ADMIN-API-KEY": getAdminApiKey(),
      },
      body: JSON.stringify({ agent }),
    });
    clearTimeout(timeout);

    if (!response.ok) {
      return NextResponse.json(
        { error: "Agent service returned an error during live crawl." },
        { status: 502 }
      );
    }

    const remoteResult = await response.json();
    return NextResponse.json({
      ok: true,
      agentServiceReached: true,
      remoteResult,
      message: `Live '${agent}' fetch completed and saved to Supabase.`,
    });
  } catch {
    return NextResponse.json(
      {
        error:
          "Agent service is unreachable. Start /agent-service on port 8000 and verify ADMIN_API_KEY.",
      },
      { status: 502 }
    );
  }
}
