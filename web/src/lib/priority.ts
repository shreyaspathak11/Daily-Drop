import type { DropWithMeta } from "@/types/database";

export interface PriorityPreset {
  tier: "P1" | "P2" | "P3" | "P4";
  label: string;
  shortLabel: string;
  score: number;
  badgeClass: string;
}

export const PRIORITY_PRESETS: PriorityPreset[] = [
  {
    tier: "P1",
    label: "P1 · Lead (98)",
    shortLabel: "P1 Lead",
    score: 98,
    badgeClass: "border-rose-400/40 bg-rose-500/20 text-rose-200",
  },
  {
    tier: "P2",
    label: "P2 · High (88)",
    shortLabel: "P2 High",
    score: 88,
    badgeClass: "border-amber-400/40 bg-amber-500/20 text-amber-200",
  },
  {
    tier: "P3",
    label: "P3 · Normal (75)",
    shortLabel: "P3 Normal",
    score: 75,
    badgeClass: "border-cyan-400/35 bg-cyan-500/15 text-cyan-200",
  },
  {
    tier: "P4",
    label: "P4 · Low (55)",
    shortLabel: "P4 Low",
    score: 55,
    badgeClass: "border-slate-500/35 bg-slate-500/15 text-slate-300",
  },
];

export function getPriorityPreset(score: number): PriorityPreset {
  if (score >= 95) return PRIORITY_PRESETS[0];
  if (score >= 85) return PRIORITY_PRESETS[1];
  if (score >= 70) return PRIORITY_PRESETS[2];
  return PRIORITY_PRESETS[3];
}

export function getIstDayKey(iso: string): string {
  const ms = Date.parse(iso);
  if (Number.isNaN(ms)) return "1970-01-01";
  return new Date(ms + 5.5 * 60 * 60 * 1000).toISOString().slice(0, 10);
}

/**
 * Orders daily news by newest calendar day (IST) first,
 * then by highest priority score within that day, then by newest timestamp.
 */
export function compareByDayAndPriority(
  a: Pick<DropWithMeta, "published_at" | "created_at" | "ai_priority_score">,
  b: Pick<DropWithMeta, "published_at" | "created_at" | "ai_priority_score">
): number {
  const isoA = a.published_at ?? a.created_at;
  const isoB = b.published_at ?? b.created_at;
  const dayA = getIstDayKey(isoA);
  const dayB = getIstDayKey(isoB);
  if (dayA !== dayB) return dayB.localeCompare(dayA);

  const priorityDiff = (b.ai_priority_score ?? 0) - (a.ai_priority_score ?? 0);
  if (priorityDiff !== 0) return priorityDiff;

  return Date.parse(isoB) - Date.parse(isoA);
}
