import crypto from "crypto";

import { NextResponse, type NextRequest } from "next/server";

import {
  buildAudioBriefingScript,
  type AudioBriefingMode,
} from "@/lib/audio-briefing";
import { getPublishedDrops } from "@/lib/data/repository";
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

function hashDropIds(ids: string[]): string {
  return crypto.createHash("sha256").update(ids.join(",")).digest("hex");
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
      voiceName: data.voice_name || "en-US-AndrewNeural",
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

  // Top News: read pre-generated AI-merged Top 5 broadcast + CDN MP3 directly from Supabase
  const supabase = createServiceSupabaseClient();
  let latestRow: StoredBriefingRow | null = null;
  let currentTopIds: string[] = [];

  if (supabase) {
    const [{ data: briefingRows }, { data: topDropRows }] = await Promise.all([
      supabase
        .from("audio_briefings")
        .select(
          "id, script_text, drop_ids, source_hash, provider_used, audio_url, voice_name, word_timings, created_at"
        )
        .eq("briefing_type", "top_news")
        .order("created_at", { ascending: false })
        .limit(1),
      supabase
        .from("drops")
        .select("id")
        .eq("status", "published")
        .order("published_at", { ascending: false, nullsFirst: false })
        .order("created_at", { ascending: false })
        .limit(5),
    ]);

    latestRow = (briefingRows?.[0] as StoredBriefingRow | undefined) ?? null;
    currentTopIds = ((topDropRows as Array<{ id: string }> | null) ?? []).map(
      (r) => String(r.id)
    );
  }

  const expectedHash =
    currentTopIds.length > 0 ? hashDropIds(currentTopIds) : "";

  // Fast path: pre-generated backend briefing + studio MP3 match the latest Top 5 drops
  if (
    latestRow &&
    latestRow.script_text?.trim() &&
    latestRow.audio_url &&
    (!expectedHash || latestRow.source_hash === expectedHash)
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
      dropIds: latestRow.drop_ids ?? currentTopIds,
      providerUsed: latestRow.provider_used,
      createdAt: latestRow.created_at,
    });
  }

  // Stale or missing audio_url: ask backend agent to generate + upload MP3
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
      dropIds: generated.drop_ids ?? currentTopIds,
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
