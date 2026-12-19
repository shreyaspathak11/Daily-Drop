"use client";

import { memo, useEffect, useRef, useState } from "react";
import Link from "next/link";
import {
  ArrowUpRight,
  Bookmark,
  MessageSquare,
  Share2,
  User,
  Volume2,
} from "lucide-react";

import { useBookmarks } from "@/components/pwa/bookmarks-provider";
import { ReactionButton } from "@/components/pwa/reaction-button";
import { usePreferences } from "@/components/settings/preferences-provider";
import { formatRelativeTime } from "@/lib/format";
import { buildPostShareText } from "@/lib/share-copy";
import type { DropWithMeta, ReactionEmoji } from "@/types/database";

interface ShortsNewsCardProps {
  drop: DropWithMeta;
  onToggleReaction: (dropId: string, emoji: ReactionEmoji) => void;
  onListenStory: (dropId: string) => void;
  onOpenComments: (drop: DropWithMeta) => void;
}

function getEditorialCoverClasses(source: DropWithMeta["source"]): string {
  switch (source) {
    case "anthropic":
      return "from-amber-600/50 via-[#2B1F2E] to-[#0D1629]";
    case "reddit":
      return "from-orange-600/50 via-[#2B1A28] to-[#0D1629]";
    case "rss":
      return "from-sky-600/50 via-[#162849] to-[#0D1629]";
    case "hackernews":
      return "from-orange-500/45 via-[#172544] to-[#0D1629]";
    case "github":
      return "from-violet-600/50 via-[#162447] to-[#0D1629]";
    case "arxiv":
      return "from-rose-600/45 via-[#1E2244] to-[#0D1629]";
    case "friend":
      return "from-cyan-600/50 via-[#162847] to-[#0D1629]";
    default:
      return "from-indigo-600/45 via-[#162645] to-[#0D1629]";
  }
}

function getSourceDisplayName(source: DropWithMeta["source"]): string {
  switch (source) {
    case "anthropic":
      return "Anthropic";
    case "reddit":
      return "Reddit";
    case "rss":
      return "AI News";
    case "hackernews":
      return "Hacker News";
    case "github":
      return "GitHub";
    case "arxiv":
      return "arXiv";
    default:
      return "Community";
  }
}

function cleanSummaryBullets(bullets: string[]): string[] {
  return bullets
    .slice(0, 3)
    .map((raw) =>
      raw
        .trim()
        .replace(
          /^(what happened|results?|key results?|impact|why it matters)\s*:\s*/i,
          ""
        )
        .replace(/\s+/g, " ")
        .trim()
    )
    .filter(Boolean)
    .map((sentence) => (/[.!?]$/.test(sentence) ? sentence : `${sentence}.`));
}

export const ShortsNewsCard = memo(function ShortsNewsCard({
  drop,
  onToggleReaction,
  onListenStory,
  onOpenComments,
}: ShortsNewsCardProps) {
  const { preferences } = usePreferences();
  const { isBookmarked, toggleBookmark } = useBookmarks();
  const [imgFailed, setImgFailed] = useState(false);
  const [coverFailed, setCoverFailed] = useState(false);
  const [sharedFeedback, setSharedFeedback] = useState(false);
  const [savedToast, setSavedToast] = useState(false);
  const [tapBurst, setTapBurst] = useState<{
    key: number;
    kind: "like" | "dislike";
  } | null>(null);
  const tapBurstTimerRef = useRef<ReturnType<typeof setTimeout> | null>(null);
  const tapCommitTimerRef = useRef<ReturnType<typeof setTimeout> | null>(null);
  const tapTrackerRef = useRef<{
    count: number;
    time: number;
    x: number;
    y: number;
  }>({ count: 0, time: 0, x: 0, y: 0 });
  const lastTouchHandledAtRef = useRef<number>(0);

  useEffect(() => {
    return () => {
      if (tapBurstTimerRef.current) clearTimeout(tapBurstTimerRef.current);
      if (tapCommitTimerRef.current) clearTimeout(tapCommitTimerRef.current);
    };
  }, []);

  const triggerGestureReaction = (kind: "like" | "dislike") => {
    setTapBurst((prev) => ({ key: (prev?.key ?? 0) + 1, kind }));
    if (tapBurstTimerRef.current) clearTimeout(tapBurstTimerRef.current);
    tapBurstTimerRef.current = setTimeout(() => setTapBurst(null), 760);

    const targetEmoji: ReactionEmoji = kind === "like" ? "👍" : "👎";
    const alreadySet = drop.reactions.some(
      (r) => r.emoji === targetEmoji && r.reactedByMe
    );
    if (!alreadySet) {
      onToggleReaction(drop.id, targetEmoji);
    }
  };

  const registerCardTap = (clientX: number, clientY: number) => {
    const now = Date.now();
    const prev = tapTrackerRef.current;
    const withinWindow =
      now - prev.time < 320 && Math.hypot(clientX - prev.x, clientY - prev.y) < 38;
    const nextCount = withinWindow ? prev.count + 1 : 1;

    tapTrackerRef.current = {
      count: nextCount,
      time: now,
      x: clientX,
      y: clientY,
    };

    if (tapCommitTimerRef.current) {
      clearTimeout(tapCommitTimerRef.current);
      tapCommitTimerRef.current = null;
    }

    if (nextCount >= 3) {
      tapTrackerRef.current = { count: 0, time: 0, x: 0, y: 0 };
      triggerGestureReaction("dislike");
      return;
    }

    if (nextCount === 2) {
      // Brief pause so a 3rd tap upgrades cleanly into Triple-Tap Dislike (👎)
      tapCommitTimerRef.current = setTimeout(() => {
        tapCommitTimerRef.current = null;
        tapTrackerRef.current = { count: 0, time: 0, x: 0, y: 0 };
        triggerGestureReaction("like");
      }, 240);
    }
  };

  const handleTouchEndGesture = (event: React.TouchEvent<HTMLDivElement>) => {
    const target = event.target as HTMLElement | null;
    if (target?.closest("button, a, [role='button']")) return;
    const touch = event.changedTouches[0];
    if (!touch) return;
    lastTouchHandledAtRef.current = Date.now();
    registerCardTap(touch.clientX, touch.clientY);
  };

  const handleClickGesture = (event: React.MouseEvent<HTMLDivElement>) => {
    // Avoid double-counting synthesized mouse click right after touch end
    if (Date.now() - lastTouchHandledAtRef.current < 500) return;
    const target = event.target as HTMLElement | null;
    if (target?.closest("button, a, [role='button']")) return;
    registerCardTap(event.clientX, event.clientY);
  };

  const bookmarked = isBookmarked(drop.id);

  const isLight = preferences.theme === "light";
  const isAmoled = preferences.theme === "amoled";

  const hasPrimaryImage = Boolean(drop.og_image_url && !imgFailed);
  const resolvedImageUrl = hasPrimaryImage
    ? drop.og_image_url!
    : !coverFailed
    ? `/api/drops/${drop.id}/cover`
    : null;
  const showImage =
    preferences.imageQuality !== "text-only" && Boolean(resolvedImageUrl);

  const headlineSizeClass =
    preferences.textSize === "small"
      ? "text-[19.5px] leading-[1.28]"
      : preferences.textSize === "large"
      ? "text-[22px] leading-[1.24]"
      : "text-[21px] leading-[1.26]";

  const bodySizeClass =
    preferences.textSize === "small"
      ? "text-[14.5px] leading-[1.58]"
      : preferences.textSize === "large"
      ? "text-[16.5px] leading-[1.48]"
      : "text-[15.5px] leading-[1.55]";

  const bulletSpacingClass =
    preferences.textSize === "large"
      ? "mt-3 space-y-2.5"
      : preferences.textSize === "small"
      ? "mt-4 space-y-3.5"
      : "mt-3.5 space-y-3";

  const summaryBullets = cleanSummaryBullets(drop.summary_bullets);
  const relativeTime = formatRelativeTime(drop.published_at ?? drop.created_at);

  const visibleReactions = drop.reactions.filter(
    (r) => r.emoji === "👍" || r.emoji === "👎"
  );

  const handleToggleBookmark = () => {
    const nowSaved = toggleBookmark(drop);
    if (nowSaved) {
      setSavedToast(true);
      setTimeout(() => setSavedToast(false), 2400);
    } else {
      setSavedToast(false);
    }
  };

  const handleShare = async () => {
    const appStoryUrl = `${window.location.origin}/drop/${drop.id}`;
    try {
      if (navigator.share) {
        await navigator.share({
          title: drop.title,
          text: buildPostShareText(drop.title, appStoryUrl, false),
          url: appStoryUrl,
        });
      } else {
        await navigator.clipboard.writeText(
          buildPostShareText(drop.title, appStoryUrl, true)
        );
        setSharedFeedback(true);
        setTimeout(() => setSharedFeedback(false), 1800);
      }
    } catch {
      // User dismissed share sheet
    }
  };

  return (
    <div
      data-drop-id={drop.id}
      className="flex h-full w-full shrink-0 snap-start snap-always flex-col"
    >
      <article
        onClick={handleClickGesture}
        onTouchEnd={handleTouchEndGesture}
        className={`relative flex h-full w-full flex-col overflow-hidden transition-colors select-none ${
          isLight
            ? "bg-white text-slate-900"
            : isAmoled
            ? "bg-black text-slate-100"
            : "bg-[#0B1120] text-slate-100"
        }`}
      >
        {/* 1. FULL-BLEED HERO MEDIA EXTENDING BEHIND TRANSPARENT TOP BAR */}
        <div
          className={`relative w-full shrink-0 overflow-hidden ${
            preferences.imageQuality === "text-only"
              ? "h-32"
              : "h-[43%] min-h-[215px] max-h-[330px]"
          } bg-slate-950`}
        >
          {showImage && resolvedImageUrl ? (
            <img
              src={resolvedImageUrl}
              alt={drop.title}
              loading="eager"
              decoding="async"
              onError={() => {
                if (hasPrimaryImage) {
                  setImgFailed(true);
                } else {
                  setCoverFailed(true);
                }
              }}
              className="relative z-10 h-full w-full object-cover"
            />
          ) : (
            <div
              className={`relative flex h-full w-full items-end bg-gradient-to-br p-4 pb-14 ${getEditorialCoverClasses(
                drop.source
              )}`}
            >
              <div
                aria-hidden
                className="pointer-events-none absolute inset-0 opacity-20"
                style={{
                  backgroundImage:
                    "radial-gradient(rgba(255,255,255,0.28) 1px, transparent 1px)",
                  backgroundSize: "18px 18px",
                }}
              />
              {preferences.imageQuality !== "text-only" && (
                <p className="relative z-10 line-clamp-2 text-base font-bold leading-snug text-white/90">
                  {drop.title}
                </p>
              )}
            </div>
          )}

          {/* Subtle top scrim for transparent nav legibility (avoids iOS foggy blur) */}
          <div
            aria-hidden
            className="pointer-events-none absolute inset-x-0 top-0 z-10 h-24 bg-gradient-to-b from-black/55 via-black/15 to-transparent"
          />

          {/* Bottom scrim for glass source pill & quick actions */}
          <div
            aria-hidden
            className="pointer-events-none absolute inset-x-0 bottom-0 z-10 h-24 bg-gradient-to-t from-black/75 via-black/30 to-transparent"
          />

          {sharedFeedback && (
            <span className="absolute right-4 top-14 z-20 rounded-full bg-emerald-400 px-2.5 py-0.5 text-[11px] font-bold text-slate-950 shadow-sm">
              Daily Drop link copied
            </span>
          )}

          {savedToast && (
            <Link
              href="/saved"
              className="absolute right-4 top-14 z-20 inline-flex items-center gap-1.5 rounded-full bg-slate-900/90 px-3 py-1 text-[11px] font-bold text-white shadow-md backdrop-blur-md"
            >
              <Bookmark className="h-3 w-3 fill-amber-300 text-amber-300" />
              <span>Saved · View</span>
            </Link>
          )}

          {/* Double-Tap Like (👍) / Triple-Tap Dislike (👎) Pop Burst */}
          {tapBurst && (
            <div
              key={tapBurst.key}
              aria-hidden
              className="pointer-events-none absolute inset-0 z-30 flex items-center justify-center"
            >
              <span
                className={`animate-dd-react-ring absolute h-24 w-24 rounded-full border-[3px] ${
                  tapBurst.kind === "like"
                    ? "border-cyan-300/90"
                    : "border-rose-400/90"
                }`}
              />
              <span
                className={`text-[70px] leading-none ${
                  tapBurst.kind === "like"
                    ? "animate-dd-double-tap drop-shadow-[0_12px_28px_rgba(14,165,233,0.65)]"
                    : "animate-dd-triple-tap drop-shadow-[0_12px_28px_rgba(244,63,94,0.6)]"
                }`}
              >
                {tapBurst.kind === "like" ? "👍" : "👎"}
              </span>
            </div>
          )}

          {/* Bottom Hero Overlay Row: Source · Time pill on left, Audio/Save/Share crisp translucent icons on right */}
          <div className="absolute inset-x-0 bottom-3 z-20 flex items-center justify-between gap-2 px-4">
            {drop.submitter ? (
              <span className="inline-flex max-w-[60%] items-center gap-1.5 rounded-full border border-white/20 bg-black/60 px-3 py-1 text-[11px] font-semibold text-white">
                <User className="h-3 w-3 shrink-0" />
                <span className="truncate">{drop.submitter.display_name}</span>
                <span className="opacity-65">·</span>
                <span className="shrink-0 opacity-85">{relativeTime}</span>
              </span>
            ) : (
              <span className="inline-flex max-w-[62%] items-center gap-1.5 rounded-full border border-white/20 bg-black/60 px-3 py-1 text-[11px] font-semibold text-white">
                <span className="truncate">
                  {getSourceDisplayName(drop.source)}
                </span>
                <span className="opacity-60">·</span>
                <span className="shrink-0 opacity-85">{relativeTime}</span>
              </span>
            )}

            <div className="flex items-center gap-1.5">
              <button
                type="button"
                onClick={() => onListenStory(drop.id)}
                title="Listen to this story"
                aria-label="Listen to this story"
                className="flex h-8 w-8 items-center justify-center rounded-full border border-white/20 bg-black/60 text-white transition hover:bg-black/75 active:scale-95"
              >
                <Volume2 className="h-3.5 w-3.5" />
              </button>
              <button
                type="button"
                onClick={handleToggleBookmark}
                title={bookmarked ? "Saved" : "Save"}
                aria-label="Bookmark story"
                className={`flex h-8 w-8 items-center justify-center rounded-full border border-white/20 bg-black/60 transition hover:bg-black/75 active:scale-95 ${
                  bookmarked ? "text-amber-300" : "text-white"
                }`}
              >
                <Bookmark
                  className={`h-3.5 w-3.5 ${bookmarked ? "fill-current" : ""}`}
                />
              </button>
              <button
                type="button"
                onClick={handleShare}
                title="Share"
                aria-label="Share story"
                className="flex h-8 w-8 items-center justify-center rounded-full border border-white/20 bg-black/60 text-white transition hover:bg-black/75 active:scale-95"
              >
                <Share2 className="h-3.5 w-3.5" />
              </button>
            </div>
          </div>
        </div>

        {/* 2. NATURAL 3-POINT EDITORIAL BODY + RIGHT-SIDE VERTICAL LIKE/DISLIKE RAIL + ACTION FOOTER */}
        <div className="relative flex min-h-0 flex-1 flex-col justify-between px-4 pb-3 pt-4">
          <div className="flex min-h-0 flex-1 items-start gap-2.5 overflow-hidden">
            <div className="flex min-h-0 flex-1 flex-col overflow-hidden pr-0.5">
              <h2
                className={`shrink-0 font-bold tracking-[-0.015em] ${headlineSizeClass} ${
                  isLight ? "text-slate-900" : "text-white"
                }`}
              >
                {drop.title}
              </h2>

              {summaryBullets.length > 0 && (
                <ul className={`${bulletSpacingClass}`}>
                  {summaryBullets.map((point, idx) => (
                    <li key={idx} className="flex items-start gap-2.5">
                      <span
                        aria-hidden
                        className={`mt-[0.55em] h-1.5 w-1.5 shrink-0 rounded-full ${
                          isLight ? "bg-indigo-500" : "bg-sky-400"
                        }`}
                      />
                      <span
                        className={`font-normal ${bodySizeClass} ${
                          isLight ? "text-slate-600" : "text-slate-300"
                        }`}
                      >
                        {point}
                      </span>
                    </li>
                  ))}
                </ul>
              )}

              {drop.squad_note && (
                <p
                  className={`mt-3 shrink-0 line-clamp-2 rounded-xl border-l-2 border-indigo-400 px-3 py-1.5 text-[12.5px] italic leading-snug ${
                    isLight
                      ? "bg-indigo-50/70 text-indigo-950"
                      : "bg-indigo-500/10 text-indigo-100"
                  }`}
                >
                  &ldquo;{drop.squad_note}&rdquo;
                </p>
              )}
            </div>

            {/* Vertical Like / Dislike stack anchored cleanly on the right above Read Story */}
            <div className="flex shrink-0 flex-col items-center justify-end gap-2 self-end pb-1">
              {visibleReactions.map((reaction) => (
                <ReactionButton
                  key={reaction.emoji}
                  reaction={reaction}
                  isLight={isLight}
                  variant="vertical"
                  onToggle={(emoji) => onToggleReaction(drop.id, emoji)}
                />
              ))}
            </div>
          </div>

          {/* Bottom Row: Tactile Add Comment Button + Read Story CTA */}
          <div
            className={`mt-2.5 flex shrink-0 items-center justify-between gap-2.5 border-t pt-2.5 ${
              isLight ? "border-slate-100" : "border-white/[0.06]"
            }`}
          >
            <button
              type="button"
              onClick={() => onOpenComments(drop)}
              aria-label="Open comments"
              className={`inline-flex items-center gap-2 rounded-full border px-4 py-2 text-xs font-bold tabular-nums shadow-sm transition active:scale-95 ${
                isLight
                  ? "border-slate-200 bg-slate-100 text-slate-800 hover:border-indigo-300 hover:bg-indigo-50/70 hover:text-indigo-700"
                  : isAmoled
                  ? "border-white/15 bg-zinc-900 text-slate-100 hover:border-sky-400/50 hover:bg-zinc-800"
                  : "border-white/12 bg-white/[0.07] text-slate-100 hover:border-sky-400/50 hover:bg-white/[0.12]"
              }`}
            >
              <MessageSquare className="h-3.5 w-3.5 stroke-[2.2]" />
              <span>
                {drop.comment_count > 0
                  ? `${drop.comment_count} ${
                      drop.comment_count === 1 ? "Comment" : "Comments"
                    }`
                  : "Add comment"}
              </span>
            </button>

            <a
              href={drop.url}
              target="_blank"
              rel="noopener noreferrer"
              className={`inline-flex items-center gap-1 rounded-full px-4 py-2 text-xs font-bold transition active:scale-95 ${
                isLight
                  ? "bg-slate-900 text-white hover:bg-slate-800"
                  : "bg-white text-slate-950 hover:bg-slate-200"
              }`}
            >
              <span>Read Story</span>
              <ArrowUpRight className="h-3.5 w-3.5 stroke-[2.4]" />
            </a>
          </div>
        </div>
      </article>
    </div>
  );
});
