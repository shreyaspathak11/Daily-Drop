import { NextResponse, type NextRequest } from "next/server";

import { isAuthorizedAdmin } from "@/lib/auth-guard";
import { getDropByIdAdmin, updateDropAdmin } from "@/lib/services/admin-service";
import { getAdminApiKey, getAgentServiceUrl } from "@/lib/supabase/config";

interface AgentRewriteResponse {
  title: string;
  ai_priority_score: number;
  tags: string[];
  summary_bullets: string[];
  tokens_used: number;
  provider_used: string;
  og_image_url?: string | null;
}

export async function POST(
  request: NextRequest,
  context: { params: Promise<{ id: string }> }
) {
  if (!(await isAuthorizedAdmin(request))) {
    return NextResponse.json({ error: "Forbidden" }, { status: 403 });
  }

  const { id } = await context.params;
  const existing = await getDropByIdAdmin(id);
  if (!existing) {
    return NextResponse.json({ error: "Drop not found" }, { status: 404 });
  }

  const agentUrl = getAgentServiceUrl();
  const adminKey = getAdminApiKey();

  try {
    const response = await fetch(`${agentUrl}/agents/rewrite-drop`, {
      method: "POST",
      headers: {
        "Content-Type": "application/json",
        "X-ADMIN-API-KEY": adminKey,
      },
      body: JSON.stringify({
        url: existing.url,
        title: existing.title,
        source: existing.source,
        existing_bullets: existing.summary_bullets,
      }),
      cache: "no-store",
    });

    if (!response.ok) {
      const errText = await response.text();
      return NextResponse.json(
        { error: `AI rewrite service error (${response.status}): ${errText.slice(0, 160)}` },
        { status: 502 }
      );
    }

    const aiResult = (await response.json()) as AgentRewriteResponse;
    const { drop: updated } = await updateDropAdmin(id, {
      title: aiResult.title || existing.title,
      summary_bullets: aiResult.summary_bullets,
      tags: aiResult.tags,
      ai_priority_score: aiResult.ai_priority_score,
      og_image_url: existing.og_image_url || aiResult.og_image_url || null,
    });

    return NextResponse.json({
      drop: updated,
      providerUsed: aiResult.provider_used,
      tokensUsed: aiResult.tokens_used,
    });
  } catch (error) {
    return NextResponse.json(
      {
        error:
          error instanceof Error
            ? `Could not reach AI service: ${error.message}`
            : "AI rewrite failed.",
      },
      { status: 502 }
    );
  }
}

