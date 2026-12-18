"use client";

import { usePreferences } from "@/components/settings/preferences-provider";

/**
 * Full-bleed Instagram/Reels-style shimmer skeleton matching ShortsNewsCard.
 * Used during initial feed load and when paginating to the next batch of stories.
 */
export function PostSkeletonCard() {
  const { preferences } = usePreferences();
  const isLight = preferences.theme === "light";
  const isAmoled = preferences.theme === "amoled";

  const surfaceBg = isLight
    ? "bg-white"
    : isAmoled
    ? "bg-black"
    : "bg-[#0B1120]";
  const mediaBg = isLight
    ? "bg-slate-200/80"
    : isAmoled
    ? "bg-zinc-900"
    : "bg-slate-800/80";
  const blockBg = isLight
    ? "bg-slate-200/90"
    : isAmoled
    ? "bg-zinc-800"
    : "bg-white/[0.08]";
  const subtleBg = isLight
    ? "bg-slate-100"
    : isAmoled
    ? "bg-zinc-900"
    : "bg-white/[0.05]";

  return (
    <div
      className={`flex h-full w-full shrink-0 snap-start snap-always flex-col overflow-hidden ${surfaceBg}`}
      aria-busy="true"
      aria-label="Loading story"
    >
      {/* Hero media shimmer block */}
      <div className={`relative h-[40%] w-full animate-pulse ${mediaBg}`}>
        <div className="absolute bottom-4 left-4 flex items-center gap-2">
          <div className={`h-6 w-24 rounded-full ${blockBg}`} />
          <div className={`h-5 w-16 rounded-full ${subtleBg}`} />
        </div>
      </div>

      {/* Content shimmer area */}
      <div className="flex flex-1 flex-col justify-between px-5 pb-5 pt-5">
        <div className="space-y-4">
          {/* Headline lines */}
          <div className="space-y-2.5">
            <div className={`h-5 w-[92%] animate-pulse rounded-lg ${blockBg}`} />
            <div className={`h-5 w-[72%] animate-pulse rounded-lg ${blockBg}`} />
          </div>

          {/* 3-line summary shimmer */}
          <div className="space-y-2.5 pt-2">
            <div className={`h-3.5 w-full animate-pulse rounded ${subtleBg}`} />
            <div className={`h-3.5 w-[94%] animate-pulse rounded ${subtleBg}`} />
            <div className={`h-3.5 w-[88%] animate-pulse rounded ${subtleBg}`} />
            <div className={`h-3.5 w-[64%] animate-pulse rounded ${subtleBg}`} />
          </div>

          {/* Tag pills */}
          <div className="flex items-center gap-2 pt-2">
            <div className={`h-6 w-16 animate-pulse rounded-full ${subtleBg}`} />
            <div className={`h-6 w-20 animate-pulse rounded-full ${subtleBg}`} />
            <div className={`h-6 w-14 animate-pulse rounded-full ${subtleBg}`} />
          </div>
        </div>

        {/* Bottom reaction & action bar shimmer */}
        <div className="space-y-3 pt-4">
          <div className="flex items-center gap-2">
            {[0, 1, 2, 3].map((idx) => (
              <div
                key={idx}
                className={`h-8 w-16 animate-pulse rounded-full ${subtleBg}`}
              />
            ))}
          </div>
          <div className="flex items-center justify-between pt-1">
            <div className="flex items-center gap-2.5">
              <div className={`h-9 w-9 animate-pulse rounded-full ${blockBg}`} />
              <div className={`h-9 w-9 animate-pulse rounded-full ${blockBg}`} />
              <div className={`h-9 w-9 animate-pulse rounded-full ${blockBg}`} />
            </div>
            <div className={`h-9 w-28 animate-pulse rounded-full ${blockBg}`} />
          </div>
        </div>
      </div>
    </div>
  );
}
