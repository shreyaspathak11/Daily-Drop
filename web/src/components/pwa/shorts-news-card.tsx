"use client";

import { useState } from "react";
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
import { usePreferences } from "@/components/settings/preferences-provider";
import { formatRelativeTime } from "@/lib/format";
import { isNegativeReaction, REACTION_METADATA } from "@/lib/reactions";
import type { DropWithMeta, ReactionEmoji } from "@/types/database";

interface ShortsNewsCardProps {
  drop: DropWithMeta;
  onToggleReaction: (dropId: string, emoji: ReactionEmoji) => void;
  onListenStory: (dropId: string) => void;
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

function buildEditorialParagraph(bullets: string[]): string {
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
    .map((sentence) => (/[.!?]$/.test(sentence) ? sentence : `${sentence}.`))
    .join(" ");
}

export function ShortsNewsCard({
  drop,
  onToggleReaction,
  onListenStory,
}: ShortsNewsCardProps) {
  const { preferences } = usePreferences();
  const { isBookmarked, toggleBookmark } = useBookmarks();
  const [imgFailed, setImgFailed] = useState(false);
  const [coverFailed, setCoverFailed] = useState(false);
  const [sharedFeedback, setSharedFeedback] = useState(false);
  const [savedToast, setSavedToast] = useState(false);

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
      ? "text-[18px] leading-[1.28]"
      : preferences.textSize === "large"
      ? "text-[22px] leading-[1.28]"
      : "text-[20px] leading-[1.28]";

  const bodySizeClass =
    preferences.textSize === "small"
      ? "text-[13.5px] leading-[1.6]"
      : preferences.textSize === "large"
      ? "text-[16.5px] leading-[1.68]"
      : "text-[15px] leading-[1.65]";

  const summaryParagraph = buildEditorialParagraph(drop.summary_bullets);
  const relativeTime = formatRelativeTime(drop.published_at ?? drop.created_at);

  const visibleReactions = drop.reactions;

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
    const shareText = summaryParagraph
      ? `${summaryParagraph.slice(0, 180)}\n\nRead on Daily Drop:`
      : "Read on Daily Drop:";
    try {
      if (navigator.share) {
        await navigator.share({
          title: drop.title,
          text: shareText,
          url: appStoryUrl,
        });
      } else {
        await navigator.clipboard.writeText(`${drop.title}\n${appStoryUrl}`);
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
        className={`flex h-full w-full flex-col overflow-hidden transition-colors ${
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
              ? "h-36"
              : "h-[44%] min-h-[220px] max-h-[330px]"
          } bg-slate-950`}
        >
          {showImage && resolvedImageUrl ? (
            <img
              src={resolvedImageUrl}
              alt={drop.title}
              loading={preferences.imageQuality === "standard" ? "lazy" : "eager"}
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

          {/* Bottom Hero Overlay Row: Source · Time pill on left, Audio/Save/Share glass icons on right */}
          <div className="absolute inset-x-0 bottom-3 z-20 flex items-center justify-between gap-2 px-4">
            {drop.submitter ? (
              <span className="inline-flex max-w-[60%] items-center gap-1.5 rounded-full border border-white/20 bg-black/45 px-3 py-1 text-[11px] font-semibold text-white backdrop-blur-md">
                <User className="h-3 w-3 shrink-0" />
                <span className="truncate">{drop.submitter.display_name}</span>
                <span className="opacity-65">·</span>
                <span className="shrink-0 opacity-85">{relativeTime}</span>
              </span>
            ) : (
              <span className="inline-flex max-w-[62%] items-center gap-1.5 rounded-full border border-white/20 bg-black/45 px-3 py-1 text-[11px] font-semibold text-white backdrop-blur-md">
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
                className="flex h-8 w-8 items-center justify-center rounded-full border border-white/20 bg-black/45 text-white backdrop-blur-md transition hover:bg-black/65 active:scale-95"
              >
                <Volume2 className="h-3.5 w-3.5" />
              </button>
              <button
                type="button"
                onClick={handleToggleBookmark}
                title={bookmarked ? "Saved" : "Save"}
                aria-label="Bookmark story"
                className={`flex h-8 w-8 items-center justify-center rounded-full border border-white/20 bg-black/45 backdrop-blur-md transition hover:bg-black/65 active:scale-95 ${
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
                className="flex h-8 w-8 items-center justify-center rounded-full border border-white/20 bg-black/45 text-white backdrop-blur-md transition hover:bg-black/65 active:scale-95"
              >
                <Share2 className="h-3.5 w-3.5" />
              </button>
            </div>
          </div>
        </div>

        {/* 2. CLEAN EDITORIAL PARAGRAPH & UNIFIED FOOTER */}
        <div className="flex min-h-0 flex-1 flex-col justify-between px-4 pb-3.5 pt-4">
          <div className="min-h-0 flex-1 overflow-y-auto pr-0.5 no-scrollbar">
            <h2
              className={`font-bold tracking-[-0.015em] ${headlineSizeClass} ${
                isLight ? "text-slate-900" : "text-white"
              }`}
            >
              {drop.title}
            </h2>

            {summaryParagraph && (
              <p
                className={`mt-3 font-normal ${bodySizeClass} ${
                  isLight ? "text-slate-600" : "text-slate-300"
                }`}
              >
                {summaryParagraph}
              </p>
            )}

            {drop.squad_note && (
              <p
                className={`mt-3 rounded-xl border-l-2 border-indigo-400 px-3 py-2 text-[13px] italic leading-relaxed ${
                  isLight
                    ? "bg-indigo-50/70 text-indigo-950"
                    : "bg-indigo-500/10 text-indigo-100"
                }`}
              >
                &ldquo;{drop.squad_note}&rdquo;
              </p>
            )}
          </div>

          {/* Single Unified Action Footer (Reactions + Chat Count + Compact Read Pill) */}
          <div
            className={`mt-3 flex shrink-0 items-center justify-between gap-2 border-t pt-3 ${
              isLight ? "border-slate-100" : "border-white/[0.06]"
            }`}
          >
            <div className="flex items-center gap-1">
              {visibleReactions.map((reaction) => {
                const meta = REACTION_METADATA[reaction.emoji];
                const negative = isNegativeReaction(reaction.emoji);
                return (
                  <button
                    key={reaction.emoji}
                    type="button"
                    title={meta?.tooltip ?? reaction.emoji}
                    aria-label={meta?.tooltip ?? reaction.emoji}
                    aria-pressed={reaction.reactedByMe}
                    onClick={() => onToggleReaction(drop.id, reaction.emoji)}
                    className={`inline-flex items-center gap-1 rounded-full border px-2 py-1 text-xs font-semibold tabular-nums transition active:scale-95 ${
                      reaction.reactedByMe
                        ? negative
                          ? isLight
                            ? "border-rose-300 bg-rose-50 text-rose-700"
                            : "border-rose-400/50 bg-rose-500/20 text-rose-200"
                          : isLight
                          ? "border-indigo-400 bg-indigo-50 text-indigo-700"
                          : "border-cyan-400/60 bg-cyan-500/20 text-white"
                        : isLight
                        ? "border-slate-200 bg-slate-50 text-slate-700 hover:border-slate-300"
                        : "border-white/10 bg-white/[0.04] text-slate-200 hover:border-white/20"
                    }`}
                  >
                    <span>{reaction.emoji}</span>
                    {meta?.showPublicCount && reaction.count > 0 && (
                      <span className="text-[11px]">{reaction.count}</span>
                    )}
                  </button>
                );
              })}
            </div>

            <div className="flex items-center gap-1.5">
              <Link
                href={`/drop/${drop.id}`}
                aria-label="Open Squad Chat"
                className={`inline-flex items-center gap-1 rounded-full border px-2.5 py-1 text-xs font-semibold tabular-nums transition ${
                  isLight
                    ? "border-slate-200 bg-slate-50 text-slate-700 hover:border-indigo-300 hover:text-indigo-700"
                    : "border-white/10 bg-white/[0.04] text-slate-200 hover:border-cyan-400/40"
                }`}
              >
                <MessageSquare className="h-3.5 w-3.5 opacity-75" />
                <span>{drop.comment_count}</span>
              </Link>

              <a
                href={drop.url}
                target="_blank"
                rel="noopener noreferrer"
                className={`inline-flex items-center gap-1 rounded-full px-3 py-1 text-xs font-semibold transition active:scale-95 ${
                  isLight
                    ? "bg-slate-900 text-white hover:bg-slate-800"
                    : "bg-white text-slate-950 hover:bg-slate-200"
                }`}
              >
                <span>Read</span>
                <ArrowUpRight className="h-3.5 w-3.5 stroke-[2.4]" />
              </a>
            </div>
          </div>
        </div>
      </article>
    </div>
  );
}
