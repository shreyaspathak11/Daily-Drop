import { NextResponse } from "next/server";

import { createFriendSubmission } from "@/lib/services/community-service";
import { notifyAdminByEmail } from "@/lib/notifications/admin-email";
import { getActiveProfile } from "@/lib/session";
import { getAdminApiKey, getAgentServiceUrl } from "@/lib/supabase/config";

export async function POST(request: Request) {
  try {
    const body = (await request.json()) as {
      url?: string;
      title?: string;
      squadNote?: string;
      notifyInstantly?: boolean;
      ogImageUrl?: string | null;
    };

    const url = (body.url || "").trim();
    if (!url || !/^https?:\/\//i.test(url)) {
      return NextResponse.json(
        { error: "A valid URL is required." },
        { status: 400 }
      );
    }

    const profile = await getActiveProfile();
    const squadNote = (body.squadNote || "").trim();

    let title = (body.title || "").trim() || new URL(url).hostname;
    let tags = ["COMMUNITY", "TECH"];
    let summaryBullets = [
      squadNote || "Community-submitted engineering link queued for review.",
      "Auto-summarization will enrich technical details on approval.",
      `Source: ${new URL(url).hostname}`,
    ];
    let aiPriorityScore = body.notifyInstantly ? 86 : 78;
    let ogImageUrl = body.ogImageUrl ?? null;

    try {
      const controller = new AbortController();
      const timeout = setTimeout(() => controller.abort(), 10000);
      const agentResp = await fetch(
        `${getAgentServiceUrl()}/agents/summarize-url`,
        {
          method: "POST",
          signal: controller.signal,
          headers: {
            "Content-Type": "application/json",
            "X-ADMIN-API-KEY": getAdminApiKey(),
          },
          body: JSON.stringify({
            url,
            title: body.title || undefined,
            squad_note: squadNote || undefined,
          }),
        }
      );
      clearTimeout(timeout);

      if (agentResp.ok) {
        const summary = (await agentResp.json()) as {
          title: string;
          tags: string[];
          summary_bullets: string[];
          ai_priority_score: number;
          og_image_url?: string | null;
        };
        title = summary.title || title;
        tags = summary.tags?.length ? summary.tags : tags;
        summaryBullets = summary.summary_bullets?.length
          ? summary.summary_bullets
          : summaryBullets;
        aiPriorityScore = summary.ai_priority_score ?? aiPriorityScore;
        ogImageUrl = summary.og_image_url ?? ogImageUrl;
      }
    } catch {
      // Agent service unreachable; keep clean fallback bullets in queue
    }

    const drop = await createFriendSubmission({
      url,
      title,
      squadNote,
      notifyInstantly: Boolean(body.notifyInstantly),
      ogImageUrl,
      tags,
      summaryBullets,
      aiPriorityScore,
      userId: profile?.id ?? null,
    });

    // Fire instant admin email alert so admin can verify & publish immediately
    void notifyAdminByEmail({
      kind: "submission",
      actorName: profile?.display_name || "Community Member",
      actorEmail: profile?.email ?? null,
      headline: drop.title,
      details:
        squadNote ||
        "A new link was submitted and auto-summarized. Open Admin Control Center to verify and publish it.",
      sourceUrl: drop.url,
      summaryBullets: drop.summary_bullets,
      urgent: Boolean(body.notifyInstantly),
      actionPath: "/admin",
    });

    return NextResponse.json({ drop }, { status: 201 });
  } catch (error) {
    if (error instanceof Error && error.message === "AUTH_REQUIRED") {
      return NextResponse.json(
        { error: "Sign in to submit a link to Daily Drop." },
        { status: 401 }
      );
    }
    return NextResponse.json(
      { error: "Failed to submit link." },
      { status: 500 }
    );
  }
}
