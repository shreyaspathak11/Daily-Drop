"use client";

import { useEffect, useState } from "react";
import Link from "next/link";
import { Bell, BellRing, MessageSquare, Users } from "lucide-react";

import { useAppData } from "@/components/pwa/app-data-provider";
import { SectionGuideTip } from "@/components/pwa/section-guide-tip";
import { usePreferences } from "@/components/settings/preferences-provider";
import { formatRelativeTime } from "@/lib/format";
import type { ActivityEvent } from "@/types/database";

interface ActivityClientProps {
  initialEvents?: ActivityEvent[];
  activeMembersToday?: number;
  totalMembers?: number;
}

function urlBase64ToUint8Array(base64String: string): Uint8Array {
  const padding = "=".repeat((4 - (base64String.length % 4)) % 4);
  const base64 = (base64String + padding).replace(/-/g, "+").replace(/_/g, "/");
  const rawData = window.atob(base64);
  const outputArray = new Uint8Array(rawData.length);
  for (let i = 0; i < rawData.length; i += 1) {
    outputArray[i] = rawData.charCodeAt(i);
  }
  return outputArray;
}

export function ActivityClient({
  initialEvents = [],
  activeMembersToday = 0,
  totalMembers = 0,
}: ActivityClientProps) {
  const { preferences } = usePreferences();
  const { activity, activityLoading, ensureActivityLoaded } = useAppData();
  const isLight = preferences.theme === "light";
  const [pushStatus, setPushStatus] = useState<string | null>(null);
  const [subscribing, setSubscribing] = useState(false);

  useEffect(() => {
    void ensureActivityLoaded(false);
  }, [ensureActivityLoaded]);

  const events = activity?.events ?? initialEvents;
  const activeCount = activity?.activeMembersToday ?? activeMembersToday;
  const totalCount = activity?.totalMembers ?? totalMembers;
  const showInlineSkeleton = activityLoading && events.length === 0;

  const handleEnablePush = async () => {
    if (!("serviceWorker" in navigator) || !("PushManager" in window)) {
      setPushStatus("Push notifications are not supported in this browser.");
      return;
    }

    const vapidKey = process.env.NEXT_PUBLIC_VAPID_PUBLIC_KEY || "";
    if (!vapidKey || vapidKey.includes("your-vapid")) {
      setPushStatus(
        "Configure NEXT_PUBLIC_VAPID_PUBLIC_KEY in .env to activate live Web Push."
      );
      return;
    }

    setSubscribing(true);
    try {
      const permission = await Notification.requestPermission();
      if (permission !== "granted") {
        setPushStatus("Notification permission was denied.");
        return;
      }

      const registration = await navigator.serviceWorker.ready;
      const subscription = await registration.pushManager.subscribe({
        userVisibleOnly: true,
        applicationServerKey: urlBase64ToUint8Array(vapidKey) as BufferSource,
      });

      const response = await fetch("/api/push/subscribe", {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify(subscription.toJSON()),
      });

      if (response.ok) {
        setPushStatus("Daily 9:00 AM IST drop alerts are enabled!");
      } else {
        setPushStatus("Failed to register push subscription.");
      }
    } catch {
      setPushStatus("Could not subscribe to push notifications.");
    } finally {
      setSubscribing(false);
    }
  };

  return (
    <div className="space-y-4">
      <div className="flex items-center justify-between">
        <h1
          className={`text-[21px] font-bold tracking-tight ${
            isLight ? "text-slate-900" : "text-white"
          }`}
        >
          Activity
        </h1>
        <span
          className={`inline-flex items-center gap-1.5 rounded-full border px-2.5 py-1 font-mono text-[11px] font-semibold ${
            isLight
              ? "border-emerald-200 bg-emerald-50 text-emerald-700"
              : "border-emerald-400/25 bg-emerald-500/10 text-emerald-300"
          }`}
        >
          <Users className="h-3.5 w-3.5" />
          {activeCount}/{Math.max(activeCount, totalCount)} active
        </span>
      </div>

      <SectionGuideTip
        sectionKey="activity"
        title="How Activity & Alerts Work"
        tips={[
          "Track live community reactions and Squad Chat discussions across today's stories.",
          "Tap any event to jump straight into that story's discussion, or enable Drop Alerts below.",
          "Your email and private 👎 signals are never shown here.",
        ]}
      />

      {/* Web Push Opt-in Card */}
      <div
        className={`rounded-2xl p-4 ${
          isLight
            ? "border border-slate-200 bg-white shadow-[0_6px_20px_rgba(15,23,42,0.06)]"
            : "card-glow-border"
        }`}
      >
        <div className="flex items-start justify-between gap-3">
          <div>
            <h2
              className={`flex items-center gap-1.5 text-sm font-bold ${
                isLight ? "text-slate-900" : "text-white"
              }`}
            >
              <BellRing
                className={`h-4 w-4 ${
                  isLight ? "text-blue-600" : "text-cyan-400"
                }`}
              />
              Drop Alerts
            </h2>
            <p
              className={`mt-1 text-xs leading-relaxed ${
                isLight ? "text-slate-500" : "text-slate-400"
              }`}
            >
              Get notified when new tech stories drop.
            </p>
          </div>
          <button
            type="button"
            disabled={subscribing}
            onClick={handleEnablePush}
            className={`inline-flex shrink-0 items-center gap-1.5 rounded-full px-3.5 py-1.5 text-xs font-bold transition hover:brightness-110 disabled:opacity-50 ${
              isLight
                ? "bg-blue-600 text-white shadow-sm hover:bg-blue-700"
                : "bg-gradient-to-r from-violet-500 to-cyan-400 text-slate-950"
            }`}
          >
            <Bell className="h-3.5 w-3.5" />
            {subscribing ? "Enabling..." : "Enable"}
          </button>
        </div>
        {pushStatus && (
          <p
            className={`mt-2.5 rounded-lg border px-3 py-1.5 text-[11px] ${
              isLight
                ? "border-blue-200 bg-blue-50 text-blue-700"
                : "border-cyan-400/20 bg-cyan-500/10 text-cyan-200"
            }`}
          >
            {pushStatus}
          </p>
        )}
      </div>

      {/* Live Timeline (content-only skeleton on first load, instant from cache thereafter) */}
      <div className="space-y-2.5">
        {showInlineSkeleton ? (
          [0, 1, 2].map((idx) => (
            <div
              key={idx}
              className={`flex animate-pulse items-start gap-3 rounded-xl border p-3.5 ${
                isLight
                  ? "border-slate-200 bg-white"
                  : "border-white/[0.08] bg-white/[0.03]"
              }`}
            >
              <div
                className={`h-8 w-8 shrink-0 rounded-full ${
                  isLight ? "bg-slate-200" : "bg-white/10"
                }`}
              />
              <div className="flex-1 space-y-2">
                <div
                  className={`h-3 w-3/4 rounded ${
                    isLight ? "bg-slate-200" : "bg-white/10"
                  }`}
                />
                <div
                  className={`h-2.5 w-1/3 rounded ${
                    isLight ? "bg-slate-100" : "bg-white/5"
                  }`}
                />
              </div>
            </div>
          ))
        ) : events.length === 0 ? (
          <p
            className={`py-8 text-center text-xs ${
              isLight ? "text-slate-500" : "text-slate-400"
            }`}
          >
            No recent activity yet. React to a story to kick things off!
          </p>
        ) : (
          events.map((event) => (
          <Link
            key={event.id}
            href={`/drop/${event.drop_id}`}
            className={`flex items-start gap-3 rounded-xl p-3.5 transition ${
              isLight
                ? "border border-slate-200 bg-white shadow-sm hover:border-blue-300"
                : "card-surface hover:border-cyan-400/35"
            }`}
          >
            <div
              className={`flex h-8 w-8 shrink-0 items-center justify-center rounded-full border text-sm ${
                isLight
                  ? "border-slate-200 bg-slate-100"
                  : "border-white/10 bg-[#1B2845]"
              }`}
            >
              {event.type === "reaction" ? (
                <span>{event.emoji || "👍"}</span>
              ) : (
                <MessageSquare
                  className={`h-4 w-4 ${
                    isLight ? "text-blue-600" : "text-cyan-300"
                  }`}
                />
              )}
            </div>
            <div className="min-w-0 flex-1">
              <p
                className={`text-xs leading-relaxed ${
                  isLight ? "text-slate-700" : "text-slate-200"
                }`}
              >
                <span
                  className={`font-semibold ${
                    isLight ? "text-slate-900" : "text-white"
                  }`}
                >
                  {event.actor_name}
                </span>{" "}
                {event.detail}
              </p>
              <span
                className={`mt-1 block font-mono text-[10px] ${
                  isLight ? "text-slate-400" : "text-slate-500"
                }`}
              >
                {formatRelativeTime(event.created_at)}
              </span>
            </div>
          </Link>
          ))
        )}
      </div>
    </div>
  );
}
