import { NextResponse, type NextRequest } from "next/server";

import {
  buildAudioBriefingScript,
  type AudioBriefingMode,
} from "@/lib/audio-briefing";
import { getPublishedDrops } from "@/lib/data/repository";
import { getActiveProfile } from "@/lib/session";
import { getAgentServiceUrl } from "@/lib/supabase/config";

interface AnchorStoryPayload {
  drop_id: string;
  title: string;
  source_label?: string;
  bullets: string[];
}

interface AnchorScriptBody {
  mode?: AudioBriefingMode;
  stories?: AnchorStoryPayload[];
}

interface AgentAnchorResponse {
  segments?: Array<{
    drop_id: string;
    anchor_script: string;
  }>;
  provider_used?: string;
}

async function fetchAnchorScriptFromAgent(
  mode: AudioBriefingMode,
  stories: AnchorStoryPayload[]
): Promise<Record<string, string> | null> {
  if (stories.length === 0) return null;

  const controller = new AbortController();
  const timeout = setTimeout(() => controller.abort(), 9000);
  try {
    const response = await fetch(`${getAgentServiceUrl()}/audio/anchor-script`, {
      method: "POST",
      signal: controller.signal,
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({
        mode,
        stories: stories.slice(0, 12).map((story) => ({
          drop_id: story.drop_id,
          title: story.title,
          source_label: story.source_label || "TECH",
          bullets: story.bullets.slice(0, 3),
        })),
      }),
    });

    if (!response.ok) return null;
    const data = (await response.json()) as AgentAnchorResponse;
    if (!Array.isArray(data.segments) || data.segments.length === 0) {
      return null;
    }

    const map: Record<string, string> = {};
    for (const seg of data.segments) {
      if (seg.drop_id && seg.anchor_script?.trim()) {
        map[seg.drop_id] = seg.anchor_script.trim();
      }
    }
    return Object.keys(map).length > 0 ? map : null;
  } catch {
    return null;
  } finally {
    clearTimeout(timeout);
  }
}

export async function GET(request: NextRequest) {
  const { searchParams } = new URL(request.url);
  const rawMode = searchParams.get("mode");
  const dropId = searchParams.get("dropId") || undefined;
  const mode: AudioBriefingMode =
    rawMode === "full" || rawMode === "single" ? rawMode : "top5";

  const profile = await getActiveProfile();
  const drops = await getPublishedDrops(profile?.id ?? null, 15);
  const targetDrops =
    mode === "single"
      ? drops.filter((d) => d.id === dropId).slice(0, 1)
      : drops.slice(0, mode === "top5" ? 5 : 12);

  const anchorOverrides = await fetchAnchorScriptFromAgent(
    mode,
    targetDrops.map((drop) => ({
      drop_id: drop.id,
      title: drop.title,
      source_label: drop.source.toUpperCase(),
      bullets: drop.summary_bullets,
    }))
  );

  const briefing = buildAudioBriefingScript(
    drops,
    mode,
    dropId,
    anchorOverrides ?? undefined
  );

  return NextResponse.json({
    briefing,
    aiEnhanced: Boolean(anchorOverrides),
  });
}

export async function POST(request: NextRequest) {
  const body = (await request.json().catch(() => ({}))) as AnchorScriptBody;
  const mode: AudioBriefingMode =
    body.mode === "full" || body.mode === "single" ? body.mode : "top5";
  const stories = Array.isArray(body.stories) ? body.stories : [];

  const overrides = await fetchAnchorScriptFromAgent(mode, stories);
  return NextResponse.json({
    segments: overrides ?? {},
    aiEnhanced: Boolean(overrides),
  });
}
