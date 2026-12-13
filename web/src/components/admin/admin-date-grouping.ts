import type { DropWithMeta } from "@/types/database";

export interface DayGroupedDrops {
  dateKey: string;
  label: string;
  items: DropWithMeta[];
}

function getIstDateKey(iso: string): string {
  const ms = Date.parse(iso);
  if (Number.isNaN(ms)) return "1970-01-01";
  const ist = new Date(ms + 5.5 * 60 * 60 * 1000);
  return ist.toISOString().slice(0, 10);
}

export function formatDayGroupLabel(dateKey: string): string {
  const nowKey = getIstDateKey(new Date().toISOString());
  const yesterdayKey = getIstDateKey(
    new Date(Date.now() - 24 * 60 * 60 * 1000).toISOString()
  );

  if (dateKey === nowKey) return "Today";
  if (dateKey === yesterdayKey) return "Yesterday";

  const parsed = new Date(`${dateKey}T12:00:00Z`);
  if (Number.isNaN(parsed.getTime())) return dateKey;
  return new Intl.DateTimeFormat("en-US", {
    weekday: "short",
    month: "short",
    day: "numeric",
  }).format(parsed);
}

export function groupDropsByDay(
  drops: DropWithMeta[],
  dateField: "created_at" | "published_at" = "created_at"
): DayGroupedDrops[] {
  const byDay = new Map<string, DropWithMeta[]>();

  for (const drop of drops) {
    const rawIso =
      dateField === "published_at"
        ? drop.published_at ?? drop.created_at
        : drop.created_at;
    const key = getIstDateKey(rawIso);
    const bucket = byDay.get(key) ?? [];
    bucket.push(drop);
    byDay.set(key, bucket);
  }

  return Array.from(byDay.entries())
    .sort(([a], [b]) => b.localeCompare(a))
    .map(([dateKey, items]) => ({
      dateKey,
      label: formatDayGroupLabel(dateKey),
      items,
    }));
}
