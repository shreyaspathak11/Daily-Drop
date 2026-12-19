"use client";

import { useEffect, useState } from "react";
import {
  CalendarClock,
  Check,
  Clock,
  Loader2,
  Plus,
  Send,
  Sparkles,
  X,
} from "lucide-react";

import { formatRelativeTime } from "@/lib/format";
import { SUPPORTED_TIMEZONES } from "@/lib/schedule-constants";
import type { AutomationSettings, ScheduleMode } from "@/types/database";

interface ScheduleSettingsCardProps {
  initialSettings: AutomationSettings;
  onSaved: (settings: AutomationSettings) => void;
  onNotify: (message: string) => void;
}

const INTERVAL_PRESETS = [1, 2, 3, 4, 6, 8, 12, 24] as const;

export function ScheduleSettingsCard({
  initialSettings,
  onSaved,
  onNotify,
}: ScheduleSettingsCardProps) {
  const [form, setForm] = useState<AutomationSettings>(initialSettings);
  const [newFetchTime, setNewFetchTime] = useState("10:00");
  const [newPublishTime, setNewPublishTime] = useState("12:00");
  const [saving, setSaving] = useState(false);

  useEffect(() => {
    setForm(initialSettings);
  }, [initialSettings]);

  const hasChanges =
    form.timezone !== initialSettings.timezone ||
    form.fetch_enabled !== initialSettings.fetch_enabled ||
    form.fetch_mode !== initialSettings.fetch_mode ||
    form.fetch_interval_hours !== initialSettings.fetch_interval_hours ||
    form.fetch_limit_per_source !== initialSettings.fetch_limit_per_source ||
    form.fetch_times.join(",") !== initialSettings.fetch_times.join(",") ||
    form.publish_enabled !== initialSettings.publish_enabled ||
    form.publish_mode !== initialSettings.publish_mode ||
    form.publish_interval_hours !== initialSettings.publish_interval_hours ||
    form.publish_batch_size !== initialSettings.publish_batch_size ||
    form.publish_times.join(",") !== initialSettings.publish_times.join(",");

  const addTimeSlot = (target: "fetch" | "publish") => {
    const raw = (target === "fetch" ? newFetchTime : newPublishTime).trim();
    if (!/^([01]\d|2[0-3]):[0-5]\d$/.test(raw)) return;
    setForm((prev) => {
      const list = target === "fetch" ? prev.fetch_times : prev.publish_times;
      if (list.includes(raw) || list.length >= 8) return prev;
      const next = [...list, raw].sort();
      return target === "fetch"
        ? { ...prev, fetch_times: next }
        : { ...prev, publish_times: next };
    });
  };

  const removeTimeSlot = (target: "fetch" | "publish", slot: string) => {
    setForm((prev) => {
      const list = target === "fetch" ? prev.fetch_times : prev.publish_times;
      if (list.length <= 1) return prev;
      const next = list.filter((item) => item !== slot);
      return target === "fetch"
        ? { ...prev, fetch_times: next }
        : { ...prev, publish_times: next };
    });
  };

  const handleSave = async () => {
    setSaving(true);
    try {
      const response = await fetch("/api/admin/schedule", {
        method: "PUT",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify(form),
      });
      const data = (await response.json()) as {
        settings?: AutomationSettings;
        error?: string;
      };
      if (!response.ok || !data.settings) {
        onNotify(data.error || "Could not save automation schedule.");
        return;
      }
      setForm(data.settings);
      onSaved(data.settings);
      onNotify("Fetch & post schedule saved! Changes apply on the next cron check.");
    } catch {
      onNotify("Network error while saving schedule.");
    } finally {
      setSaving(false);
    }
  };

  const renderModeToggle = (
    current: ScheduleMode,
    onChange: (mode: ScheduleMode) => void
  ) => (
    <div className="inline-flex rounded-xl border border-white/10 bg-[#0A1020] p-0.5 text-[11px] font-semibold">
      <button
        type="button"
        onClick={() => onChange("interval")}
        className={`rounded-lg px-2.5 py-1 transition ${
          current === "interval"
            ? "bg-cyan-500/20 text-cyan-200"
            : "text-slate-400 hover:text-slate-200"
        }`}
      >
        Every X Hours
      </button>
      <button
        type="button"
        onClick={() => onChange("fixed_times")}
        className={`rounded-lg px-2.5 py-1 transition ${
          current === "fixed_times"
            ? "bg-cyan-500/20 text-cyan-200"
            : "text-slate-400 hover:text-slate-200"
        }`}
      >
        Daily Times
      </button>
    </div>
  );

  return (
    <div className="card-surface rounded-3xl p-5">
      <div className="flex flex-wrap items-center justify-between gap-3 border-b border-white/[0.07] pb-4">
        <div>
          <h3 className="flex items-center gap-2 text-base font-bold text-white">
            <CalendarClock className="h-4.5 w-4.5 text-cyan-400" />
            Fetch &amp; Post Schedule
          </h3>
          <p className="mt-1 text-xs text-slate-400">
            Control when AI crawlers fetch fresh news and when Daily Drop auto-posts stories.
            Evaluated every 15 min automatically — no redeploy needed.
          </p>
        </div>

        <div className="flex flex-wrap items-center gap-2">
          <select
            aria-label="Schedule Timezone"
            value={form.timezone}
            onChange={(e) =>
              setForm((prev) => ({ ...prev, timezone: e.target.value }))
            }
            className="rounded-xl border border-white/10 bg-[#0D1528] px-3 py-2 text-xs font-semibold text-slate-200 outline-none focus:border-cyan-400/50"
          >
            {SUPPORTED_TIMEZONES.map((tz) => (
              <option key={tz.value} value={tz.value}>
                {tz.label}
              </option>
            ))}
          </select>

          <button
            type="button"
            disabled={saving || !hasChanges}
            onClick={() => void handleSave()}
            className={`inline-flex items-center gap-1.5 rounded-full px-4 py-2 text-xs font-bold transition ${
              hasChanges
                ? "bg-cyan-400 text-slate-950 hover:bg-cyan-300"
                : "border border-white/10 bg-white/[0.04] text-slate-400"
            } disabled:opacity-60`}
          >
            {saving ? (
              <Loader2 className="h-3.5 w-3.5 animate-spin" />
            ) : (
              <Check className="h-3.5 w-3.5" />
            )}
            {saving ? "Saving..." : hasChanges ? "Save Schedule" : "Saved"}
          </button>
        </div>
      </div>

      <div className="mt-4 grid grid-cols-1 gap-4 lg:grid-cols-2">
        {/* 1. FETCH SCHEDULE */}
        <div className="rounded-2xl border border-white/[0.08] bg-[#0B1222]/90 p-4">
          <div className="flex items-center justify-between gap-2">
            <div className="flex items-center gap-2">
              <span className="flex h-8 w-8 items-center justify-center rounded-xl border border-violet-400/30 bg-violet-500/15 text-violet-300">
                <Sparkles className="h-4 w-4" />
              </span>
              <div>
                <h4 className="text-sm font-bold text-white">Fetching News</h4>
                <p className="text-[11px] text-slate-400">
                  Crawls all 7 sources into Unposted queue
                </p>
              </div>
            </div>

            <button
              type="button"
              onClick={() =>
                setForm((prev) => ({
                  ...prev,
                  fetch_enabled: !prev.fetch_enabled,
                }))
              }
              className={`rounded-full border px-3 py-1 font-mono text-[10px] font-bold uppercase transition ${
                form.fetch_enabled
                  ? "border-emerald-400/40 bg-emerald-500/15 text-emerald-300"
                  : "border-white/10 bg-white/[0.04] text-slate-400"
              }`}
            >
              {form.fetch_enabled ? "Active" : "Paused"}
            </button>
          </div>

          <div
            className={`mt-4 space-y-3.5 transition-opacity ${
              form.fetch_enabled ? "opacity-100" : "pointer-events-none opacity-45"
            }`}
          >
            <div className="flex items-center justify-between gap-2">
              <span className="text-xs font-medium text-slate-300">Timing Mode</span>
              {renderModeToggle(form.fetch_mode, (mode) =>
                setForm((prev) => ({ ...prev, fetch_mode: mode }))
              )}
            </div>

            {form.fetch_mode === "interval" ? (
              <div>
                <p className="mb-2 text-[11px] text-slate-400">
                  Fetch fresh stories every:
                </p>
                <div className="flex flex-wrap gap-1.5">
                  {INTERVAL_PRESETS.map((hrs) => (
                    <button
                      key={hrs}
                      type="button"
                      onClick={() =>
                        setForm((prev) => ({ ...prev, fetch_interval_hours: hrs }))
                      }
                      className={`rounded-lg border px-2.5 py-1 font-mono text-xs font-semibold transition ${
                        form.fetch_interval_hours === hrs
                          ? "border-violet-400/60 bg-violet-500/25 text-violet-100"
                          : "border-white/10 bg-white/[0.03] text-slate-300 hover:border-white/25"
                      }`}
                    >
                      {hrs}h
                    </button>
                  ))}
                </div>
              </div>
            ) : (
              <div>
                <p className="mb-2 text-[11px] text-slate-400">
                  Fetch at these daily times ({form.timezone}):
                </p>
                <div className="flex flex-wrap gap-1.5">
                  {form.fetch_times.map((slot) => (
                    <span
                      key={slot}
                      className="inline-flex items-center gap-1 rounded-full border border-violet-400/35 bg-violet-500/15 px-2.5 py-1 font-mono text-xs font-semibold text-violet-100"
                    >
                      <Clock className="h-3 w-3 opacity-80" />
                      {slot}
                      {form.fetch_times.length > 1 && (
                        <button
                          type="button"
                          onClick={() => removeTimeSlot("fetch", slot)}
                          aria-label={`Remove fetch time ${slot}`}
                          className="ml-0.5 rounded-full p-0.5 hover:bg-white/15"
                        >
                          <X className="h-3 w-3" />
                        </button>
                      )}
                    </span>
                  ))}
                </div>
                <div className="mt-2.5 flex items-center gap-2">
                  <input
                    type="time"
                    value={newFetchTime}
                    onChange={(e) => setNewFetchTime(e.target.value)}
                    className="rounded-xl border border-white/10 bg-[#111B33] px-2.5 py-1.5 font-mono text-xs text-white outline-none focus:border-violet-400/50"
                  />
                  <button
                    type="button"
                    onClick={() => addTimeSlot("fetch")}
                    className="inline-flex items-center gap-1 rounded-xl border border-violet-400/30 bg-violet-500/15 px-3 py-1.5 text-xs font-semibold text-violet-100 hover:bg-violet-500/25"
                  >
                    <Plus className="h-3.5 w-3.5" />
                    Add Time
                  </button>
                </div>
              </div>
            )}

            <div className="flex items-center justify-between border-t border-white/[0.06] pt-3">
              <label
                htmlFor="fetch-limit-select"
                className="text-xs font-medium text-slate-300"
              >
                Stories fetched per channel
              </label>
              <select
                id="fetch-limit-select"
                value={form.fetch_limit_per_source}
                onChange={(e) =>
                  setForm((prev) => ({
                    ...prev,
                    fetch_limit_per_source: Number(e.target.value),
                  }))
                }
                className="rounded-lg border border-white/10 bg-[#111B33] px-2.5 py-1 font-mono text-xs text-white outline-none"
              >
                {[2, 3, 4, 5, 6, 8].map((n) => (
                  <option key={n} value={n}>
                    {n} / source
                  </option>
                ))}
              </select>
            </div>
          </div>

          <p className="mt-3 font-mono text-[10px] text-slate-500">
            Last scheduled fetch:{" "}
            {form.last_fetch_at
              ? formatRelativeTime(form.last_fetch_at)
              : "Not recorded yet"}
          </p>
        </div>

        {/* 2. POST / AUTO-PUBLISH SCHEDULE */}
        <div className="rounded-2xl border border-white/[0.08] bg-[#0B1222]/90 p-4">
          <div className="flex items-center justify-between gap-2">
            <div className="flex items-center gap-2">
              <span className="flex h-8 w-8 items-center justify-center rounded-xl border border-emerald-400/30 bg-emerald-500/15 text-emerald-300">
                <Send className="h-4 w-4" />
              </span>
              <div>
                <h4 className="text-sm font-bold text-white">
                  Posting News (Auto-Publish)
                </h4>
                <p className="text-[11px] text-slate-400">
                  Publishes scheduled/top drafts + updates daily audio
                </p>
              </div>
            </div>

            <button
              type="button"
              onClick={() =>
                setForm((prev) => ({
                  ...prev,
                  publish_enabled: !prev.publish_enabled,
                }))
              }
              className={`rounded-full border px-3 py-1 font-mono text-[10px] font-bold uppercase transition ${
                form.publish_enabled
                  ? "border-emerald-400/40 bg-emerald-500/15 text-emerald-300"
                  : "border-white/10 bg-white/[0.04] text-slate-400"
              }`}
            >
              {form.publish_enabled ? "Active" : "Paused"}
            </button>
          </div>

          <div
            className={`mt-4 space-y-3.5 transition-opacity ${
              form.publish_enabled
                ? "opacity-100"
                : "pointer-events-none opacity-45"
            }`}
          >
            <div className="flex items-center justify-between gap-2">
              <span className="text-xs font-medium text-slate-300">Timing Mode</span>
              {renderModeToggle(form.publish_mode, (mode) =>
                setForm((prev) => ({ ...prev, publish_mode: mode }))
              )}
            </div>

            {form.publish_mode === "interval" ? (
              <div>
                <p className="mb-2 text-[11px] text-slate-400">
                  Auto-post top stories every:
                </p>
                <div className="flex flex-wrap gap-1.5">
                  {INTERVAL_PRESETS.map((hrs) => (
                    <button
                      key={hrs}
                      type="button"
                      onClick={() =>
                        setForm((prev) => ({
                          ...prev,
                          publish_interval_hours: hrs,
                        }))
                      }
                      className={`rounded-lg border px-2.5 py-1 font-mono text-xs font-semibold transition ${
                        form.publish_interval_hours === hrs
                          ? "border-emerald-400/60 bg-emerald-500/25 text-emerald-100"
                          : "border-white/10 bg-white/[0.03] text-slate-300 hover:border-white/25"
                      }`}
                    >
                      {hrs}h
                    </button>
                  ))}
                </div>
              </div>
            ) : (
              <div>
                <p className="mb-2 text-[11px] text-slate-400">
                  Post at these daily times ({form.timezone}):
                </p>
                <div className="flex flex-wrap gap-1.5">
                  {form.publish_times.map((slot) => (
                    <span
                      key={slot}
                      className="inline-flex items-center gap-1 rounded-full border border-emerald-400/35 bg-emerald-500/15 px-2.5 py-1 font-mono text-xs font-semibold text-emerald-100"
                    >
                      <Clock className="h-3 w-3 opacity-80" />
                      {slot}
                      {form.publish_times.length > 1 && (
                        <button
                          type="button"
                          onClick={() => removeTimeSlot("publish", slot)}
                          aria-label={`Remove publish time ${slot}`}
                          className="ml-0.5 rounded-full p-0.5 hover:bg-white/15"
                        >
                          <X className="h-3 w-3" />
                        </button>
                      )}
                    </span>
                  ))}
                </div>
                <div className="mt-2.5 flex items-center gap-2">
                  <input
                    type="time"
                    value={newPublishTime}
                    onChange={(e) => setNewPublishTime(e.target.value)}
                    className="rounded-xl border border-white/10 bg-[#111B33] px-2.5 py-1.5 font-mono text-xs text-white outline-none focus:border-emerald-400/50"
                  />
                  <button
                    type="button"
                    onClick={() => addTimeSlot("publish")}
                    className="inline-flex items-center gap-1 rounded-xl border border-emerald-400/30 bg-emerald-500/15 px-3 py-1.5 text-xs font-semibold text-emerald-100 hover:bg-emerald-500/25"
                  >
                    <Plus className="h-3.5 w-3.5" />
                    Add Time
                  </button>
                </div>
              </div>
            )}

            <div className="flex items-center justify-between border-t border-white/[0.06] pt-3">
              <label
                htmlFor="publish-batch-select"
                className="text-xs font-medium text-slate-300"
              >
                Stories posted per batch
              </label>
              <select
                id="publish-batch-select"
                value={form.publish_batch_size}
                onChange={(e) =>
                  setForm((prev) => ({
                    ...prev,
                    publish_batch_size: Number(e.target.value),
                  }))
                }
                className="rounded-lg border border-white/10 bg-[#111B33] px-2.5 py-1 font-mono text-xs text-white outline-none"
              >
                {[1, 2, 3, 4, 5, 6, 8, 10].map((n) => (
                  <option key={n} value={n}>
                    {n} stories
                  </option>
                ))}
              </select>
            </div>
          </div>

          <p className="mt-3 font-mono text-[10px] text-slate-500">
            Last scheduled post:{" "}
            {form.last_publish_at
              ? formatRelativeTime(form.last_publish_at)
              : "Not recorded yet"}
          </p>
        </div>
      </div>
    </div>
  );
}
