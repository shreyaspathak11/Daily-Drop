import {
  DEFAULT_AUTOMATION_SETTINGS,
  SUPPORTED_TIMEZONES,
} from "@/lib/schedule-constants";
import { createServiceSupabaseClient } from "@/lib/supabase/server";
import type { AutomationSettings, ScheduleMode } from "@/types/database";

function clampInt(value: unknown, fallback: number, min: number, max: number): number {
  const num = Number(value);
  if (!Number.isFinite(num)) return fallback;
  return Math.max(min, Math.min(max, Math.round(num)));
}

function normalizeMode(value: unknown, fallback: ScheduleMode): ScheduleMode {
  return value === "fixed_times" || value === "interval" ? value : fallback;
}

function normalizeTimeList(value: unknown, fallback: string[]): string[] {
  if (!Array.isArray(value)) return fallback;
  const cleaned = value
    .map((item) => String(item).trim())
    .filter((item) => /^([01]\d|2[0-3]):[0-5]\d$/.test(item));
  const unique = Array.from(new Set(cleaned)).sort();
  return unique.length > 0 ? unique.slice(0, 8) : fallback;
}

export function normalizeAutomationRow(
  row: Partial<AutomationSettings> | null | undefined
): AutomationSettings {
  if (!row) return { ...DEFAULT_AUTOMATION_SETTINGS };
  const tzValues: string[] = SUPPORTED_TIMEZONES.map((t) => t.value);
  const timezone =
    typeof row.timezone === "string" && tzValues.includes(row.timezone)
      ? row.timezone
      : DEFAULT_AUTOMATION_SETTINGS.timezone;

  return {
    timezone,
    fetch_enabled:
      typeof row.fetch_enabled === "boolean"
        ? row.fetch_enabled
        : DEFAULT_AUTOMATION_SETTINGS.fetch_enabled,
    fetch_mode: normalizeMode(row.fetch_mode, DEFAULT_AUTOMATION_SETTINGS.fetch_mode),
    fetch_interval_hours: clampInt(
      row.fetch_interval_hours,
      DEFAULT_AUTOMATION_SETTINGS.fetch_interval_hours,
      1,
      24
    ),
    fetch_times: normalizeTimeList(
      row.fetch_times,
      DEFAULT_AUTOMATION_SETTINGS.fetch_times
    ),
    fetch_limit_per_source: clampInt(
      row.fetch_limit_per_source,
      DEFAULT_AUTOMATION_SETTINGS.fetch_limit_per_source,
      1,
      10
    ),
    publish_enabled:
      typeof row.publish_enabled === "boolean"
        ? row.publish_enabled
        : DEFAULT_AUTOMATION_SETTINGS.publish_enabled,
    publish_mode: normalizeMode(
      row.publish_mode,
      DEFAULT_AUTOMATION_SETTINGS.publish_mode
    ),
    publish_interval_hours: clampInt(
      row.publish_interval_hours,
      DEFAULT_AUTOMATION_SETTINGS.publish_interval_hours,
      1,
      24
    ),
    publish_times: normalizeTimeList(
      row.publish_times,
      DEFAULT_AUTOMATION_SETTINGS.publish_times
    ),
    publish_batch_size: clampInt(
      row.publish_batch_size,
      DEFAULT_AUTOMATION_SETTINGS.publish_batch_size,
      1,
      10
    ),
    last_fetch_at: row.last_fetch_at ?? null,
    last_publish_at: row.last_publish_at ?? null,
    updated_at: row.updated_at ?? null,
  };
}

export async function getAutomationSettings(): Promise<AutomationSettings> {
  const supabase = createServiceSupabaseClient();
  if (!supabase) return { ...DEFAULT_AUTOMATION_SETTINGS };

  const { data } = await supabase
    .from("automation_settings")
    .select("*")
    .eq("id", "default")
    .maybeSingle();

  return normalizeAutomationRow(data as Partial<AutomationSettings> | null);
}

export async function saveAutomationSettings(
  input: Partial<AutomationSettings>
): Promise<AutomationSettings> {
  const supabase = createServiceSupabaseClient();
  if (!supabase) {
    throw new Error("Supabase service client is not configured.");
  }

  const normalized = normalizeAutomationRow(input);
  const nowIso = new Date().toISOString();

  const { data, error } = await supabase
    .from("automation_settings")
    .upsert(
      {
        id: "default",
        timezone: normalized.timezone,
        fetch_enabled: normalized.fetch_enabled,
        fetch_mode: normalized.fetch_mode,
        fetch_interval_hours: normalized.fetch_interval_hours,
        fetch_times: normalized.fetch_times,
        fetch_limit_per_source: normalized.fetch_limit_per_source,
        publish_enabled: normalized.publish_enabled,
        publish_mode: normalized.publish_mode,
        publish_interval_hours: normalized.publish_interval_hours,
        publish_times: normalized.publish_times,
        publish_batch_size: normalized.publish_batch_size,
        updated_at: nowIso,
      },
      { onConflict: "id" }
    )
    .select("*")
    .single();

  if (error) {
    throw new Error(error.message);
  }

  return normalizeAutomationRow(data as Partial<AutomationSettings>);
}
