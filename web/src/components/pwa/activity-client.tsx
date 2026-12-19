"use client";

import Link from "next/link";
import { MessageSquare } from "lucide-react";

import { SectionGuideTip } from "@/components/pwa/section-guide-tip";
import { usePreferences } from "@/components/settings/preferences-provider";
import { useActivityFeedQuery } from "@/hooks/use-daily-queries";
import { formatRelativeTime } from "@/lib/format";
import type { ActivityEvent } from "@/types/database";

interface ActivityClientProps {
  initialEvents?: ActivityEvent[];
}

export function ActivityClient({ initialEvents = [] }: ActivityClientProps) {
  const { preferences } = usePreferences();
  const { data: activity, isPending } = useActivityFeedQuery();
  const isLight = preferences.theme === "light";
  const isAmoled = preferences.theme === "amoled";

  const events = activity?.events ?? initialEvents;
  const showInlineSkeleton = isPending && events.length === 0;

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
      </div>

      <SectionGuideTip
        sectionKey="activity"
        title="How Activity Works"
        tips={[
          "See trending likes and comments across today's stories anonymously.",
          "Tap any item to jump straight to that story on the Home feed. Enable Drop Alerts anytime in Settings.",
        ]}
      />

      {/* Live Anonymous Timeline (content-only skeleton on first load, instant from cache thereafter) */}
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
              href={`/?drop=${encodeURIComponent(event.drop_id)}`}
              className={`flex items-start gap-3 rounded-xl p-3.5 transition ${
                isLight
                  ? "border border-slate-200 bg-white shadow-sm hover:border-blue-300"
                  : isAmoled
                  ? "border border-white/10 bg-[#0B0E17] hover:border-cyan-400/35"
                  : "card-surface hover:border-cyan-400/35"
              }`}
            >
              <div
                className={`flex h-8 w-8 shrink-0 items-center justify-center rounded-full border text-sm ${
                  isLight
                    ? "border-slate-200 bg-slate-100"
                    : isAmoled
                    ? "border-white/10 bg-zinc-900"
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
                    Someone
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
