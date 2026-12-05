import type { DropWithMeta } from "@/types/database";

export type AudioBriefingMode = "top5" | "full" | "single";

export interface AudioTranscriptSegment {
  id: string;
  badge: string;
  dropId: string | null;
  title: string;
  spokenText: string;
  estimatedSeconds: number;
}

export interface AudioBriefingScript {
  mode: AudioBriefingMode;
  headline: string;
  totalSeconds: number;
  segments: AudioTranscriptSegment[];
}

export interface SubtitleLine {
  id: string;
  dropId: string | null;
  storyIndex: number;
  text: string;
}

const ANCHOR_TRANSITIONS = [
  "Welcome to Daily Drop. Leading today's tech briefing, ",
  "Moving over to our next story, ",
  "Meanwhile, across the tech world, ",
  "Also catching attention right now, ",
  "And wrapping up today's briefing, ",
];

function estimateSpeechSeconds(text: string): number {
  const words = text.trim().split(/\s+/).filter(Boolean).length;
  return Math.max(3, Math.round((words / 155) * 60));
}

function cleanSpokenSentence(raw: string): string {
  return raw
    .trim()
    .replace(
      /^(what happened|results?|key results?|impact|why it matters)\s*:\s*/i,
      ""
    )
    .replace(/[*_`#]+/g, "")
    .replace(/\s+/g, " ")
    .trim();
}

function summarizeForAnchor(drop: DropWithMeta): string {
  const cleanBullets = drop.summary_bullets
    .map(cleanSpokenSentence)
    .filter(Boolean)
    .map((b) => (/[.!?]$/.test(b) ? b : `${b}.`));

  return cleanBullets.slice(0, 3).join(" ");
}

export function splitIntoSubtitleLines(
  segments: AudioTranscriptSegment[]
): SubtitleLine[] {
  const lines: SubtitleLine[] = [];

  segments.forEach((segment, storyIndex) => {
    const cleaned = segment.spokenText.replace(/\s+/g, " ").trim();
    if (!cleaned) return;

    // Split on sentence boundaries while keeping abbreviations intact where possible
    const rawSentences = cleaned
      .split(/(?<=[.!?])\s+(?=[A-Z0-9"“])/)
      .map((s) => s.trim())
      .filter(Boolean);

    const sentences = rawSentences.length > 0 ? rawSentences : [cleaned];

    sentences.forEach((sentence, lineIdx) => {
      lines.push({
        id: `${segment.id}-line-${lineIdx}`,
        dropId: segment.dropId,
        storyIndex,
        text: sentence,
      });
    });
  });

  return lines;
}

export function buildAudioBriefingScript(
  drops: DropWithMeta[],
  mode: AudioBriefingMode = "top5",
  singleDropId?: string,
  anchorOverrides?: Record<string, string>
): AudioBriefingScript {
  if (mode === "single") {
    const target =
      drops.find((d) => d.id === singleDropId) ?? drops[0] ?? null;

    if (!target) {
      return {
        mode,
        headline: "Audio",
        totalSeconds: 0,
        segments: [],
      };
    }

    const aiText = anchorOverrides?.[target.id]?.trim();
    const headline = cleanSpokenSentence(target.title).replace(/\.$/, "");
    const body = summarizeForAnchor(target);
    const spokenText =
      aiText || `${headline}. ${body}`.replace(/\s+/g, " ").trim();

    const segments: AudioTranscriptSegment[] = [
      {
        id: `single-${target.id}`,
        badge: "AUDIO",
        dropId: target.id,
        title: target.title,
        spokenText,
        estimatedSeconds: estimateSpeechSeconds(spokenText),
      },
    ];

    return {
      mode,
      headline: "Audio",
      totalSeconds: segments.reduce((sum, s) => sum + s.estimatedSeconds, 0),
      segments,
    };
  }

  const selected = mode === "top5" ? drops.slice(0, 5) : drops.slice(0, 12);
  if (selected.length === 0) {
    return {
      mode,
      headline: "Top News",
      totalSeconds: 0,
      segments: [],
    };
  }

  const segments: AudioTranscriptSegment[] = selected.map((drop, idx) => {
    const aiText = anchorOverrides?.[drop.id]?.trim();
    const headline = cleanSpokenSentence(drop.title).replace(/\.$/, "");
    const body = summarizeForAnchor(drop);
    const lead = ANCHOR_TRANSITIONS[Math.min(idx, ANCHOR_TRANSITIONS.length - 1)];
    const outro =
      idx === selected.length - 1 && selected.length > 1
        ? " That's your Daily Drop."
        : "";
    const spokenText =
      aiText || `${lead}${headline}. ${body}${outro}`.replace(/\s+/g, " ").trim();

    return {
      id: `story-${drop.id}`,
      badge: "TOP NEWS",
      dropId: drop.id,
      title: drop.title,
      spokenText,
      estimatedSeconds: estimateSpeechSeconds(spokenText),
    };
  });

  return {
    mode,
    headline: "Top News",
    totalSeconds: segments.reduce((sum, s) => sum + s.estimatedSeconds, 0),
    segments,
  };
}

export function formatDuration(seconds: number): string {
  const mins = Math.floor(seconds / 60);
  const secs = seconds % 60;
  return `${mins}:${secs.toString().padStart(2, "0")}`;
}
