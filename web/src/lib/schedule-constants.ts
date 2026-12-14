import type { AutomationSettings } from "@/types/database";

export const SUPPORTED_TIMEZONES = [
  { value: "Asia/Kolkata", label: "IST (Asia/Kolkata)" },
  { value: "UTC", label: "UTC" },
  { value: "America/New_York", label: "EST (America/New_York)" },
  { value: "America/Los_Angeles", label: "PST (America/Los_Angeles)" },
  { value: "Europe/London", label: "GMT (Europe/London)" },
] as const;

export const DEFAULT_AUTOMATION_SETTINGS: AutomationSettings = {
  timezone: "Asia/Kolkata",
  fetch_enabled: true,
  fetch_mode: "interval",
  fetch_interval_hours: 4,
  fetch_times: ["08:00", "14:00", "20:00"],
  fetch_limit_per_source: 3,
  publish_enabled: true,
  publish_mode: "interval",
  publish_interval_hours: 4,
  publish_times: ["09:00", "18:00"],
  publish_batch_size: 5,
  last_fetch_at: null,
  last_publish_at: null,
  updated_at: null,
};
