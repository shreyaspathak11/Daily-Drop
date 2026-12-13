import { NextResponse, type NextRequest } from "next/server";

import { isAuthorizedAdmin } from "@/lib/auth-guard";
import { updateDropAdmin } from "@/lib/services/admin-service";
import { getDropDetail } from "@/lib/services/drops-service";
import { getAdminApiKey, getAgentServiceUrl } from "@/lib/supabase/config";

export async function POST(
  request: NextRequest,
  context: { params: Promise<{ id: string }> }
) {
  if (!(await isAuthorizedAdmin(request))) {
    return NextResponse.json({ error: "Forbidden" }, { status: 403 });
  }

  const { id } = await context.params;
  const body = (await request.json().catch(() => ({}))) as {
    publishInstantly?: boolean;
  };

  const detail = await getDropDetail(id);
  if (!detail) {
    return NextResponse.json({ error: "Submission not found" }, { status: 404 });
  }

  const drop = detail.drop;
  let title = drop.title;
  let tags = drop.tags;
  let summaryBullets = drop.summary_bullets;
  let aiScore = drop.ai_priority_score || 84;

  try {
    const controller = new AbortController();
    const timeout = setTimeout(() => controller.abort(), 8000);
    const response = await fetch(
      `${getAgentServiceUrl()}/agents/summarize-url`,
      {
        method: "POST",
        signal: controller.signal,
        headers: {
          "Content-Type": "application/json",
          "X-ADMIN-API-KEY": getAdminApiKey(),
        },
        body: JSON.stringify({
          url: drop.url,
          title: drop.title,
          squad_note: drop.squad_note || undefined,
        }),
      }
    );
    clearTimeout(timeout);

    if (response.ok) {
      const summary = (await response.json()) as {
        title: string;
        tags: string[];
        summary_bullets: string[];
        ai_priority_score: number;
      };
      title = summary.title || title;
      tags = summary.tags?.length ? summary.tags : tags;
      summaryBullets = summary.summary_bullets?.length
        ? summary.summary_bullets
        : summaryBullets;
      aiScore = summary.ai_priority_score || aiScore;
    }
  } catch {
    if (summaryBullets.length < 3) {
      summaryBullets = [
        drop.squad_note || `Community highlight: ${drop.title}.`,
        "Reviewed and approved for the upcoming Daily Drop cycle.",
        `Explore implementation notes and benchmarks at ${new URL(drop.url).hostname}.`,
      ];
    }
  }

  const { drop: updated } = await updateDropAdmin(id, {
    title,
    tags,
    summary_bullets: summaryBullets,
    ai_priority_score: aiScore,
    status: body.publishInstantly ? "published" : "scheduled",
  });

  return NextResponse.json({ drop: updated });
}

