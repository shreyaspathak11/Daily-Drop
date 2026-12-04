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

export function getCountdownToNextIstDrop(now = new Date()): string {
  // Next 9:00 AM IST = 03:30 UTC
  const nextDropUtc = new Date(
    Date.UTC(
      now.getUTCFullYear(),
      now.getUTCMonth(),
      now.getUTCDate(),
      3,
      30,
      0
    )
  );

  if (nextDropUtc.getTime() <= now.getTime()) {
    nextDropUtc.setUTCDate(nextDropUtc.getUTCDate() + 1);
  }

  const totalMinutes = Math.max(
    0,
    Math.floor((nextDropUtc.getTime() - now.getTime()) / 60000)
  );
  const hours = Math.floor(totalMinutes / 60);
  const minutes = totalMinutes % 60;
  return `${hours}h ${minutes}m`;
}

