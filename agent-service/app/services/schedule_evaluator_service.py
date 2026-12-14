from datetime import UTC, datetime, timedelta, timezone, tzinfo
from zoneinfo import ZoneInfo, ZoneInfoNotFoundError

from app.models.schedule import AutomationSettingsRecord, ScheduleDueResponse

_FALLBACK_OFFSETS: dict[str, timedelta] = {
    "Asia/Kolkata": timedelta(hours=5, minutes=30),
    "UTC": timedelta(0),
    "America/New_York": timedelta(hours=-5),
    "America/Los_Angeles": timedelta(hours=-8),
    "Europe/London": timedelta(0),
}
_INTERVAL_GRACE_SECONDS = 300  # 5-minute grace for GitHub Actions cron jitter
_FIXED_SLOT_WINDOW_MINUTES = 95


class ScheduleEvaluatorService:
    """Evaluates whether scheduled fetch or publish jobs are due based on AutomationSettings."""

    def resolve_timezone(self, tz_name: str) -> tzinfo:
        try:
            return ZoneInfo(tz_name)
        except (ZoneInfoNotFoundError, KeyError, ValueError):
            offset = _FALLBACK_OFFSETS.get(tz_name, timedelta(hours=5, minutes=30))
            return timezone(offset)

    def _parse_iso(self, value: str | None) -> datetime | None:
        if not value:
            return None
        try:
            dt = datetime.fromisoformat(value.replace("Z", "+00:00"))
            return dt if dt.tzinfo else dt.replace(tzinfo=UTC)
        except ValueError:
            return None

    def _parse_clock_slots(self, raw_times: list[str]) -> list[tuple[int, int]]:
        slots: list[tuple[int, int]] = []
        for item in raw_times:
            parts = str(item).strip().split(":")
            if len(parts) != 2:
                continue
            try:
                hour = int(parts[0])
                minute = int(parts[1])
            except ValueError:
                continue
            if 0 <= hour <= 23 and 0 <= minute <= 59:
                slots.append((hour, minute))
        return sorted(set(slots))

    def evaluate_job(
        self,
        *,
        enabled: bool,
        mode: str,
        interval_hours: int,
        times: list[str],
        last_run_iso: str | None,
        timezone_name: str,
        now_utc: datetime | None = None,
    ) -> tuple[bool, str, str | None]:
        now = (now_utc or datetime.now(UTC)).astimezone(UTC)
        if not enabled:
            return False, "disabled", None

        last_run = self._parse_iso(last_run_iso)
        tz = self.resolve_timezone(timezone_name)

        if mode == "fixed_times":
            slots = self._parse_clock_slots(times)
            if not slots:
                return False, "no_times_configured", None

            now_local = now.astimezone(tz)
            candidate_datetimes: list[datetime] = []
            for day_offset in (-1, 0, 1):
                day = (now_local + timedelta(days=day_offset)).date()
                for hour, minute in slots:
                    candidate_datetimes.append(
                        datetime(day.year, day.month, day.day, hour, minute, tzinfo=tz)
                    )
            candidate_datetimes.sort()

            past_slots = [dt for dt in candidate_datetimes if dt <= now_local]
            future_slots = [dt for dt in candidate_datetimes if dt > now_local]
            next_slot_iso = future_slots[0].astimezone(UTC).isoformat() if future_slots else None

            if not past_slots:
                return False, "waiting_for_first_slot", next_slot_iso

            latest_slot_utc = past_slots[-1].astimezone(UTC)
            age_minutes = (now - latest_slot_utc).total_seconds() / 60.0
            slot_label = past_slots[-1].strftime("%H:%M")

            already_ran_for_slot = last_run is not None and last_run >= latest_slot_utc - timedelta(
                minutes=2
            )
            if already_ran_for_slot:
                return False, f"already_ran_for_{slot_label}", next_slot_iso

            if age_minutes <= _FIXED_SLOT_WINDOW_MINUTES:
                return True, f"due_for_slot_{slot_label}", next_slot_iso

            return False, f"outside_window_for_{slot_label}", next_slot_iso

        # Default: interval mode
        interval_sec = max(1, interval_hours) * 3600
        if last_run is None:
            return True, "first_run", now.isoformat()

        elapsed_sec = (now - last_run).total_seconds()
        next_run_utc = last_run + timedelta(seconds=interval_sec)
        if elapsed_sec >= (interval_sec - _INTERVAL_GRACE_SECONDS):
            return True, f"interval_{interval_hours}h_elapsed", next_run_utc.isoformat()

        remaining_min = max(1, int((interval_sec - elapsed_sec) // 60))
        return False, f"next_in_{remaining_min}m", next_run_utc.isoformat()

    def evaluate(
        self,
        config: AutomationSettingsRecord,
        now_utc: datetime | None = None,
    ) -> ScheduleDueResponse:
        fetch_due, fetch_reason, next_fetch_at = self.evaluate_job(
            enabled=config.fetch_enabled,
            mode=config.fetch_mode,
            interval_hours=config.fetch_interval_hours,
            times=config.fetch_times,
            last_run_iso=config.last_fetch_at,
            timezone_name=config.timezone,
            now_utc=now_utc,
        )
        publish_due, publish_reason, next_publish_at = self.evaluate_job(
            enabled=config.publish_enabled,
            mode=config.publish_mode,
            interval_hours=config.publish_interval_hours,
            times=config.publish_times,
            last_run_iso=config.last_publish_at,
            timezone_name=config.timezone,
            now_utc=now_utc,
        )
        return ScheduleDueResponse(
            timezone=config.timezone,
            fetch_due=fetch_due,
            fetch_limit_per_source=config.fetch_limit_per_source,
            fetch_reason=fetch_reason,
            next_fetch_at=next_fetch_at,
            publish_due=publish_due,
            publish_batch_size=config.publish_batch_size,
            publish_reason=publish_reason,
            next_publish_at=next_publish_at,
        )
