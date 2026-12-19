export function formatHeaderDate(date = new Date()): string {
  return date
    .toLocaleDateString("en-US", {
      weekday: "long",
      month: "short",
      day: "numeric",
    })
    .toUpperCase();
}

export function formatAdminDate(date = new Date()): string {
  return date
    .toLocaleDateString("en-US", {
      weekday: "long",
      month: "short",
      day: "numeric",
      year: "numeric",
    })
    .toUpperCase();
}

export function formatRelativeTime(isoString: string): string {
  const diffMs = Date.now() - new Date(isoString).getTime();
  const minutes = Math.max(1, Math.floor(diffMs / 60000));
  if (minutes < 60) return `${minutes}m ago`;
  const hours = Math.floor(minutes / 60);
  if (hours < 24) return `${hours}h ago`;
  const days = Math.floor(hours / 24);
  return `${days}d ago`;
}

import type { AutomationSettings } from "@/types/database";

export interface NextPublishScheduleInfo {
  enabled: boolean;
  countdown: string;
  slotLabel: string;
  summaryLabel: string;
}

function formatClock12h(hhmm: string): string {
  const [hRaw, mRaw] = hhmm.split(":");
  const h = Number(hRaw);
  const m = Number(mRaw);
  if (!Number.isFinite(h) || !Number.isFinite(m)) return hhmm;
  const suffix = h >= 12 ? "PM" : "AM";
  const hour12 = h % 12 === 0 ? 12 : h % 12;
  return `${hour12}:${String(m).padStart(2, "0")} ${suffix}`;
}

function shortTzLabel(tz: string): string {
  switch (tz) {
    case "Asia/Kolkata":
      return "IST";
    case "America/New_York":
      return "EST";
    case "America/Los_Angeles":
      return "PST";
    case "Europe/London":
      return "GMT";
    default:
      return "UTC";
  }
}

function formatDurationMinutes(totalMinutes: number): string {
  if (totalMinutes <= 0) return "Due now";
  const hours = Math.floor(totalMinutes / 60);
  const minutes = totalMinutes % 60;
  if (hours === 0) return `${minutes}m`;
  return `${hours}h ${minutes}m`;
}

export function getNextScheduledPublishInfo(
  settings: AutomationSettings,
  now = new Date()
): NextPublishScheduleInfo {
  const tzShort = shortTzLabel(settings.timezone);

  if (!settings.publish_enabled) {
    return {
      enabled: false,
      countdown: "Paused",
      slotLabel: "Auto-Post Off",
      summaryLabel: "Auto-posting paused — manual posting only",
    };
  }

  if (settings.publish_mode === "fixed_times") {
    const validSlots = [...settings.publish_times]
      .filter((t) => /^([01]\d|2[0-3]):[0-5]\d$/.test(t))
      .sort();

    if (validSlots.length === 0) {
      return {
        enabled: true,
        countdown: "No times",
        slotLabel: "No time set",
        summaryLabel: "Add at least one posting time",
      };
    }

    // Current local hour/minute in the configured timezone
    const parts = new Intl.DateTimeFormat("en-GB", {
      timeZone: settings.timezone,
      hour: "2-digit",
      minute: "2-digit",
      hour12: false,
    }).formatToParts(now);
    const nowH = Number(parts.find((p) => p.type === "hour")?.value ?? "0");
    const nowM = Number(parts.find((p) => p.type === "minute")?.value ?? "0");
    const nowTotalMin = nowH * 60 + nowM;

    let bestDiffMin = Infinity;
    let bestSlot = validSlots[0];

    for (const slot of validSlots) {
      const [sh, sm] = slot.split(":").map(Number);
      const slotTotalMin = sh * 60 + sm;
      let diff = slotTotalMin - nowTotalMin;
      if (diff <= 0) diff += 24 * 60;
      if (diff < bestDiffMin) {
        bestDiffMin = diff;
        bestSlot = slot;
      }
    }

    const formattedSlot = `${formatClock12h(bestSlot)} ${tzShort}`;
    return {
      enabled: true,
      countdown: formatDurationMinutes(bestDiffMin),
      slotLabel: formattedSlot,
      summaryLabel: `Daily at ${validSlots.map(formatClock12h).join(", ")} ${tzShort}`,
    };
  }

  // Interval mode
  const intervalHours = Math.max(1, settings.publish_interval_hours || 4);
  if (!settings.last_publish_at) {
    return {
      enabled: true,
      countdown: "Next check",
      slotLabel: `Every ${intervalHours}h`,
      summaryLabel: `Auto-posts every ${intervalHours}h (${settings.publish_batch_size} stories)`,
    };
  }

  const lastMs = Date.parse(settings.last_publish_at);
  if (Number.isNaN(lastMs)) {
    return {
      enabled: true,
      countdown: "Next check",
      slotLabel: `Every ${intervalHours}h`,
      summaryLabel: `Auto-posts every ${intervalHours}h`,
    };
  }

  const nextMs = lastMs + intervalHours * 60 * 60 * 1000;
  const diffMin = Math.max(0, Math.floor((nextMs - now.getTime()) / 60000));
  return {
    enabled: true,
    countdown: formatDurationMinutes(diffMin),
    slotLabel: `Every ${intervalHours}h`,
    summaryLabel: `Auto-posts every ${intervalHours}h (${settings.publish_batch_size} stories)`,
  };
}

