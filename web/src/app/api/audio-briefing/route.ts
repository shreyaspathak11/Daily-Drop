import { NextResponse, type NextRequest } from "next/server";

import {
  buildAudioBriefingScript,
  type AudioBriefingMode,
} from "@/lib/audio-briefing";
import { getPublishedDrops } from "@/lib/data/repository";
import { getActiveProfile } from "@/lib/session";

export async function GET(request: NextRequest) {
  const { searchParams } = new URL(request.url);
  const rawMode = searchParams.get("mode");
  const dropId = searchParams.get("dropId") || undefined;
  const mode: AudioBriefingMode =
    rawMode === "full" || rawMode === "single" ? rawMode : "top5";

  const profile = await getActiveProfile();
  const drops = await getPublishedDrops(profile?.id ?? null, 15);
  const briefing = buildAudioBriefingScript(drops, mode, dropId);

  return NextResponse.json({ briefing });
}

