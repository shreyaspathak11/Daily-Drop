import { NextResponse, type NextRequest } from "next/server";

import { isAuthorizedAdmin } from "@/lib/auth-guard";
import { getAdminApiKey, getAgentServiceUrl } from "@/lib/supabase/config";

export const maxDuration = 60;

export async function POST(request: NextRequest) {
  if (!(await isAuthorizedAdmin(request))) {
    return NextResponse.json({ error: "Forbidden" }, { status: 403 });
  }

  const body = (await request.json().catch(() => ({}))) as {
    limit?: number;
    dry_run?: boolean;
  };

  try {
    const controller = new AbortController();
    const timeout = setTimeout(() => controller.abort(), 50_000);
    const response = await fetch(`${getAgentServiceUrl()}/agents/filter-drafts`, {
      method: "POST",
      signal: controller.signal,
      headers: {
        "Content-Type": "application/json",
        "X-ADMIN-API-KEY": getAdminApiKey(),
      },
      body: JSON.stringify({
        limit: body.limit ?? 40,
        dry_run: body.dry_run ?? false,
      }),
    });
    clearTimeout(timeout);

    if (!response.ok) {
      const errorText = await response.text().catch(() => "");
      console.error(
        `[admin/agents/filter-drafts] upstream error status=${response.status} body=${errorText.slice(0, 300)}`
      );
      return NextResponse.json(
        { error: "Editorial filter agent returned an error." },
        { status: 502 }
      );
    }

    const result = await response.json();
    return NextResponse.json(result);
  } catch (error) {
    console.error("[admin/agents/filter-drafts] request failed:", error);
    return NextResponse.json(
      { error: "Could not reach the editorial filter agent." },
      { status: 502 }
    );
  }
}
