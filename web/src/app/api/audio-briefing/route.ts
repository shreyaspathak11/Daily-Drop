import { NextResponse, type NextRequest } from "next/server";

import {
  buildAudioBriefingScript,
  type AudioBriefingMode,
} from "@/lib/audio-briefing";
import { DEFAULT_AUDIO_VOICE, getTodayEditionKey } from "@/lib/constants";
import { getPublishedDrops } from "@/lib/services/drops-service";
import { getActiveProfile } from "@/lib/session";
import { getAgentServiceUrl } from "@/lib/supabase/config";
import { createServiceSupabaseClient } from "@/lib/supabase/server";

export interface WordTiming {
  text: string;
  offsetMs: number;
  durationMs: number;
  charStart: number;
  charEnd: number;
}

interface StoredBriefingRow {
  id: string;
  script_text: string;
  drop_ids: string[] | null;
  source_hash: string;
  provider_used: string;
  audio_url: string | null;
  voice_name: string | null;
  word_timings: WordTiming[] | null;
  created_at: string;
}

interface AgentTopBriefingResponse {
  id?: string | null;
  script_text?: string;
  drop_ids?: string[];
  source_hash?: string;
  provider_used?: string;
  audio_url?: string | null;
  voice_name?: string | null;
  word_timings?: WordTiming[];
  created_at?: string | null;
}

interface AgentSynthesizeResponse {
  audio_base64?: string;
  voice_name?: string;
  word_timings?: WordTiming[];
  duration_ms?: number;
}

async function fetchBackendTopBriefing(): Promise<AgentTopBriefingResponse | null> {
  const controller = new AbortController();
  const timeout = setTimeout(() => controller.abort(), 16000);
  try {
    const response = await fetch(`${getAgentServiceUrl()}/audio/top-briefing`, {
      method: "GET",
      cache: "no-store",
      signal: controller.signal,
    });
    if (!response.ok) return null;
    const data = (await response.json()) as AgentTopBriefingResponse;
    return data.script_text?.trim() ? data : null;
  } catch {
    return null;
  } finally {
    clearTimeout(timeout);
  }
}

async function synthesizeSingleStoryAudio(
  text: string
): Promise<{ audioUrl: string; voiceName: string; wordTimings: WordTiming[] } | null> {
  if (!text.trim()) return null;
  const controller = new AbortController();
  const timeout = setTimeout(() => controller.abort(), 12000);
  try {
    const response = await fetch(`${getAgentServiceUrl()}/audio/synthesize`, {
      method: "POST",
      cache: "no-store",
      signal: controller.signal,
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({ text }),
    });
    if (!response.ok) return null;
    const data = (await response.json()) as AgentSynthesizeResponse;
    if (!data.audio_base64) return null;
    return {
      audioUrl: `data:audio/mpeg;base64,${data.audio_base64}`,
      voiceName: data.voice_name || DEFAULT_AUDIO_VOICE,
      wordTimings: Array.isArray(data.word_timings) ? data.word_timings : [],
    };
  } catch {
    return null;
  } finally {
    clearTimeout(timeout);
  }
}

export async function GET(request: NextRequest) {
  const profile = await getActiveProfile();
  if (!profile) {
    return NextResponse.json(
      { error: "Sign in required for Audio Briefing." },
      { status: 401 }
    );
  }

  const { searchParams } = new URL(request.url);
  const rawMode = searchParams.get("mode");
  const dropId = searchParams.get("dropId") || undefined;
  const mode: AudioBriefingMode =
    rawMode === "full" || rawMode === "single" ? rawMode : "top5";

  // Single-story audio: return exact Short's text + neural MP3 if available
  if (mode === "single") {
    const drops = await getPublishedDrops(profile.id, 15);
    const script = buildAudioBriefingScript(drops, "single", dropId);
    const scriptText = script.segments.map((s) => s.spokenText).join(" ").trim();
    const synth = await synthesizeSingleStoryAudio(scriptText);

    return NextResponse.json({
      mode: "single",
      scriptText,
      audioUrl: synth?.audioUrl ?? null,
      voiceName: synth?.voiceName ?? null,
      wordTimings: synth?.wordTimings ?? [],
      dropIds: dropId ? [dropId] : [],
      providerUsed: synth ? "edge-neural-tts" : "story-exact",
    });
  }

  // Top News: serve today's once-a-day cached MP3 + script directly from Supabase
  const supabase = createServiceSupabaseClient();
  let latestRow: StoredBriefingRow | null = null;

  if (supabase) {
    const { data: briefingRows } = await supabase
      .from("audio_briefings")
      .select(
        "id, script_text, drop_ids, source_hash, provider_used, audio_url, voice_name, word_timings, created_at"
      )
      .eq("briefing_type", "top_news")
      .order("created_at", { ascending: false })
      .limit(1);

    latestRow = (briefingRows?.[0] as StoredBriefingRow | undefined) ?? null;
  }

  const todayEdition = getTodayEditionKey();

  // Fast path: today's once-a-day briefing + studio MP3 is already recorded
  if (
    latestRow &&
    latestRow.script_text?.trim() &&
    latestRow.audio_url &&
    latestRow.source_hash === todayEdition
  ) {
    return NextResponse.json({
      mode: "top5",
      id: latestRow.id,
      scriptText: latestRow.script_text.trim(),
      audioUrl: latestRow.audio_url,
      voiceName: latestRow.voice_name ?? "en-US-AndrewNeural",
      wordTimings: Array.isArray(latestRow.word_timings)
        ? latestRow.word_timings
        : [],
      dropIds: latestRow.drop_ids ?? [],
      providerUsed: latestRow.provider_used,
      createdAt: latestRow.created_at,
    });
  }

  // First play of the day (or missing MP3): ask agent-service to record today's edition once
  const generated = await fetchBackendTopBriefing();
  if (generated?.script_text?.trim()) {
    return NextResponse.json({
      mode: "top5",
      id: generated.id ?? null,
      scriptText: generated.script_text.trim(),
      audioUrl: generated.audio_url ?? latestRow?.audio_url ?? null,
      voiceName: generated.voice_name ?? "en-US-AndrewNeural",
      wordTimings: Array.isArray(generated.word_timings)
        ? generated.word_timings
        : [],
      dropIds: generated.drop_ids ?? [],
      providerUsed: generated.provider_used ?? "agent-service",
      createdAt: generated.created_at ?? null,
    });
  }

  if (latestRow?.script_text?.trim()) {
    return NextResponse.json({
      mode: "top5",
      id: latestRow.id,
      scriptText: latestRow.script_text.trim(),
      audioUrl: latestRow.audio_url ?? null,
      voiceName: latestRow.voice_name ?? null,
      wordTimings: Array.isArray(latestRow.word_timings)
        ? latestRow.word_timings
        : [],
      dropIds: latestRow.drop_ids ?? [],
      providerUsed: latestRow.provider_used,
      createdAt: latestRow.created_at,
    });
  }

  const drops = await getPublishedDrops(profile.id, 5);
  const fallback = buildAudioBriefingScript(drops, "top5");
  return NextResponse.json({
    mode: "top5",
    scriptText: fallback.segments.map((s) => s.spokenText).join(" ").trim(),
    audioUrl: null,
    voiceName: null,
    wordTimings: [],
    dropIds: drops.map((d) => d.id),
    providerUsed: "narrative-fallback",
  });
}
