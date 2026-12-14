from typing import Literal

from pydantic import BaseModel, Field

ScheduleMode = Literal["interval", "fixed_times"]
ScheduleJobName = Literal["fetch", "publish"]


class AutomationSettingsRecord(BaseModel):
    timezone: str = "Asia/Kolkata"
    fetch_enabled: bool = True
    fetch_mode: ScheduleMode = "interval"
    fetch_interval_hours: int = Field(default=4, ge=1, le=24)
    fetch_times: list[str] = Field(default_factory=lambda: ["08:00", "14:00", "20:00"])
    fetch_limit_per_source: int = Field(default=3, ge=1, le=10)
    publish_enabled: bool = True
    publish_mode: ScheduleMode = "interval"
    publish_interval_hours: int = Field(default=4, ge=1, le=24)
    publish_times: list[str] = Field(default_factory=lambda: ["09:00", "18:00"])
    publish_batch_size: int = Field(default=5, ge=1, le=10)
    last_fetch_at: str | None = None
    last_publish_at: str | None = None


class ScheduleDueResponse(BaseModel):
    timezone: str
    fetch_due: bool
    fetch_limit_per_source: int
    fetch_reason: str
    next_fetch_at: str | None = None
    publish_due: bool
    publish_batch_size: int
    publish_reason: str
    next_publish_at: str | None = None


class MarkScheduleRanRequest(BaseModel):
    job: ScheduleJobName


class MarkScheduleRanResponse(BaseModel):
    ok: bool = True
    job: ScheduleJobName
    recorded_at: str
