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

interface StoredBriefingRow {
  id: string;
  script_text: string;
  drop_ids: string[] | null;
  source_hash: string;
  provider_used: string;
  created_at: string;
}

interface AgentTopBriefingResponse {
  id?: string | null;
  script_text?: string;
  drop_ids?: string[];
  source_hash?: string;
  provider_used?: string;
  created_at?: string | null;
}

function hashDropIds(ids: string[]): string {
  return crypto.createHash("sha256").update(ids.join(",")).digest("hex");
}

async function fetchBackendTopBriefing(): Promise<AgentTopBriefingResponse | null> {
  const controller = new AbortController();
  const timeout = setTimeout(() => controller.abort(), 14000);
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

  // Single-story audio: return that exact Short's clean headline + paragraph
  if (mode === "single") {
    const drops = await getPublishedDrops(profile.id, 15);
    const script = buildAudioBriefingScript(drops, "single", dropId);
    const scriptText = script.segments.map((s) => s.spokenText).join(" ").trim();
    return NextResponse.json({
      mode: "single",
      scriptText,
      dropIds: dropId ? [dropId] : [],
      providerUsed: "story-exact",
    });
  }

  // Top News: read pre-generated AI-merged Top 5 broadcast directly from Supabase
  const supabase = createServiceSupabaseClient();
  let latestRow: StoredBriefingRow | null = null;
  let currentTopIds: string[] = [];

  if (supabase) {
    const [{ data: briefingRows }, { data: topDropRows }] = await Promise.all([
      supabase
        .from("audio_briefings")
        .select("id, script_text, drop_ids, source_hash, provider_used, created_at")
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

  // Fast path: pre-generated backend briefing matches the current Top 5 published drops
  if (
    latestRow &&
    latestRow.script_text?.trim() &&
    (!expectedHash || latestRow.source_hash === expectedHash)
  ) {
    return NextResponse.json({
      mode: "top5",
      id: latestRow.id,
      scriptText: latestRow.script_text.trim(),
      dropIds: latestRow.drop_ids ?? currentTopIds,
      providerUsed: latestRow.provider_used,
      createdAt: latestRow.created_at,
    });
  }

  // Stale or not yet generated: ask backend agent to merge Top 5 & store in Supabase
  const generated = await fetchBackendTopBriefing();
  if (generated?.script_text?.trim()) {
    return NextResponse.json({
      mode: "top5",
      id: generated.id ?? null,
      scriptText: generated.script_text.trim(),
      dropIds: generated.drop_ids ?? currentTopIds,
      providerUsed: generated.provider_used ?? "agent-service",
      createdAt: generated.created_at ?? null,
    });
  }

  // Fallback to most recent stored briefing if agent-service is temporarily unreachable
  if (latestRow?.script_text?.trim()) {
    return NextResponse.json({
      mode: "top5",
      id: latestRow.id,
      scriptText: latestRow.script_text.trim(),
      dropIds: latestRow.drop_ids ?? [],
      providerUsed: latestRow.provider_used,
      createdAt: latestRow.created_at,
    });
  }

  // Final local fallback
  const drops = await getPublishedDrops(profile.id, 5);
  const fallback = buildAudioBriefingScript(drops, "top5");
  return NextResponse.json({
    mode: "top5",
    scriptText: fallback.segments.map((s) => s.spokenText).join(" ").trim(),
    dropIds: drops.map((d) => d.id),
    providerUsed: "narrative-fallback",
  });
}
