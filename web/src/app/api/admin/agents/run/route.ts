import { NextResponse, type NextRequest } from "next/server";

import { isAuthorizedAdmin } from "@/lib/auth-guard";
import { getAdminApiKey, getAgentServiceUrl } from "@/lib/supabase/config";
import type { AgentName } from "@/types/database";

export const maxDuration = 120;

const AGENT_FETCH_TIMEOUT_MS = 110_000;

export async function POST(request: NextRequest) {
  if (!(await isAuthorizedAdmin(request))) {
    return NextResponse.json({ error: "Forbidden" }, { status: 403 });
  }

  const body = (await request.json().catch(() => ({}))) as {
    agent?: AgentName;
    limit_per_source?: number;
  };
  const agent: AgentName = body.agent || "all";
  const limitPerSource = body.limit_per_source ?? (agent === "all" ? 4 : 6);

  try {
    const controller = new AbortController();
    const timeout = setTimeout(() => controller.abort(), AGENT_FETCH_TIMEOUT_MS);
    const response = await fetch(`${getAgentServiceUrl()}/agents/fetch-live`, {
      method: "POST",
      signal: controller.signal,
      headers: {
        "Content-Type": "application/json",
        "X-ADMIN-API-KEY": getAdminApiKey(),
      },
      body: JSON.stringify({ agent, limit_per_source: limitPerSource }),
    });
    clearTimeout(timeout);

    if (!response.ok) {
      const errorBody = await response.text().catch(() => "");
      console.error(
        `[admin/agents/run] agent-service failed status=${response.status} body=${errorBody.slice(0, 500)}`
      );
      return NextResponse.json(
        {
          error: "Agent service returned an error during live crawl.",
          upstreamStatus: response.status,
        },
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
  } catch (error) {
    const isTimeout = error instanceof Error && error.name === "AbortError";
    console.error("[admin/agents/run] Failed to reach agent-service:", error);

    if (isTimeout) {
      return NextResponse.json(
        {
          error:
            "Agent crawl timed out waiting for a response, but may still finish saving drafts in the background. Refresh shortly.",
        },
        { status: 504 }
      );
    }

    return NextResponse.json(
      {
        error:
          "Agent service is unreachable. Verify AGENT_SERVICE_URL and ADMIN_API_KEY.",
      },
      { status: 502 }
    );
  }
}
