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

function estimateSpeechSeconds(text: string): number {
  const words = text.trim().split(/\s+/).filter(Boolean).length;
  // ~155 words/min conversational news pace
  return Math.max(3, Math.round((words / 155) * 60));
}

function summarizeForSpeech(drop: DropWithMeta): string {
  const cleanBullets = drop.summary_bullets
    .map((b) =>
      b
        .trim()
        .replace(
          /^(what happened|results?|key results?|impact|why it matters)\s*:\s*/i,
          ""
        )
        .replace(/\s+/g, " ")
    )
    .filter(Boolean)
    .map((b) => (/[.!?]$/.test(b) ? b : `${b}.`));

  return cleanBullets.slice(0, 3).join(" ");
}

export function buildAudioBriefingScript(
  drops: DropWithMeta[],
  mode: AudioBriefingMode = "top5",
  singleDropId?: string
): AudioBriefingScript {
  if (mode === "single") {
    const target =
      drops.find((d) => d.id === singleDropId) ?? drops[0] ?? null;

    if (!target) {
      return {
        mode,
        headline: "Story Audio",
        totalSeconds: 0,
        segments: [],
      };
    }

    const spokenBody = summarizeForSpeech(target);
    const introText = `${target.title}.`;
    const segments: AudioTranscriptSegment[] = [
      {
        id: `single-title-${target.id}`,
        badge: "HEADLINE",
        dropId: target.id,
        title: target.title,
        spokenText: introText,
        estimatedSeconds: estimateSpeechSeconds(introText),
      },
      {
        id: `single-body-${target.id}`,
        badge: "SUMMARY",
        dropId: target.id,
        title: "Key Takeaways",
        spokenText: spokenBody,
        estimatedSeconds: estimateSpeechSeconds(spokenBody),
      },
    ];

    if (target.squad_note) {
      const noteText = `Squad note: ${target.squad_note}`;
      segments.push({
        id: `single-note-${target.id}`,
        badge: "NOTE",
        dropId: target.id,
        title: "Squad Note",
        spokenText: noteText,
        estimatedSeconds: estimateSpeechSeconds(noteText),
      });
    }

    return {
      mode,
      headline: target.title,
      totalSeconds: segments.reduce((sum, s) => sum + s.estimatedSeconds, 0),
      segments,
    };
  }

  const selected = mode === "top5" ? drops.slice(0, 5) : drops;
  const count = selected.length;
  const segments: AudioTranscriptSegment[] = [];

  if (count === 0) {
    return {
      mode,
      headline: mode === "top5" ? "Top 5 News Briefing" : "Full Feed Audio",
      totalSeconds: 0,
      segments: [],
    };
  }

  const introSpoken =
    mode === "top5"
      ? `Welcome to Daily Drop. The top ${count} tech and AI news stories of the day are:`
      : `Welcome to Daily Drop Full Feed Audio. Here are all ${count} stories in today's feed:`;

  segments.push({
    id: "briefing-intro",
    badge: "INTRO",
    dropId: null,
    title: mode === "top5" ? `Top ${count} News of the Day` : `Full Feed (${count} Stories)`,
    spokenText: introSpoken,
    estimatedSeconds: estimateSpeechSeconds(introSpoken),
  });

  selected.forEach((drop, idx) => {
    const num = idx + 1;
    const summaryText = summarizeForSpeech(drop);
    const spokenText = `Number ${num}. ${drop.title}. ${summaryText}`;
    segments.push({
      id: `story-${drop.id}`,
      badge: `#${num}`,
      dropId: drop.id,
      title: drop.title,
      spokenText,
      estimatedSeconds: estimateSpeechSeconds(spokenText),
    });
  });

  const outroSpoken =
    "That's your Daily Drop audio briefing. Tap any story to open the full article or join the Squad Chat.";
  segments.push({
    id: "briefing-outro",
    badge: "OUTRO",
    dropId: null,
    title: "Briefing Complete",
    spokenText: outroSpoken,
    estimatedSeconds: estimateSpeechSeconds(outroSpoken),
  });

  return {
    mode,
    headline:
      mode === "top5"
        ? `Top ${count} News Audio`
        : `Full Feed Audio (${count} Stories)`,
    totalSeconds: segments.reduce((sum, s) => sum + s.estimatedSeconds, 0),
    segments,
  };
}

export function formatDuration(seconds: number): string {
  const mins = Math.floor(seconds / 60);
  const secs = seconds % 60;
  return `${mins}:${secs.toString().padStart(2, "0")}`;
}

