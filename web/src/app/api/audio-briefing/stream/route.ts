import { NextResponse, type NextRequest } from "next/server";

import { buildAudioBriefingScript } from "@/lib/audio-briefing";
import { getPublishedDrops } from "@/lib/services/drops-service";
import { getActiveProfile } from "@/lib/session";
import { getAgentServiceUrl } from "@/lib/supabase/config";

/**
 * Progressive audio/mpeg stream proxy for single-story narration.
 * Streams chunks directly from agent-service `/audio/stream` as soon as the
 * first audio frame is generated (no Base64 JSON buffering delay).
 */
export async function GET(request: NextRequest) {
  const profile = await getActiveProfile();
  if (!profile) {
    return NextResponse.json(
      { error: "Sign in required for Audio Briefing." },
      { status: 401 }
    );
  }

  const { searchParams } = new URL(request.url);
  const dropId = searchParams.get("dropId") || undefined;
  if (!dropId) {
    return NextResponse.json({ error: "dropId is required" }, { status: 400 });
  }

  const drops = await getPublishedDrops(profile.id, 30);
  const script = buildAudioBriefingScript(drops, "single", dropId);
  const scriptText = script.segments
    .map((s) => s.spokenText)
    .join(" ")
    .trim();

  if (!scriptText) {
    return NextResponse.json({ error: "Story script not found" }, { status: 404 });
  }

  const controller = new AbortController();
  const timeout = setTimeout(() => controller.abort(), 20_000);

  try {
    const upstream = await fetch(`${getAgentServiceUrl()}/audio/stream`, {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({ text: scriptText }),
      signal: controller.signal,
    });

    if (!upstream.ok || !upstream.body) {
      return NextResponse.json(
        { error: "Audio stream temporarily unavailable" },
        { status: 503 }
      );
    }

    return new Response(upstream.body, {
      status: 200,
      headers: {
        "Content-Type": "audio/mpeg",
        "Cache-Control": "private, max-age=86400",
        "X-Audio-Mode": "progressive-stream",
      },
    });
  } catch {
    return NextResponse.json(
      { error: "Audio stream timed out" },
      { status: 504 }
    );
  } finally {
    clearTimeout(timeout);
  }
}
