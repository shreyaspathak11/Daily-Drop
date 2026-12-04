"use client";

import { useState } from "react";
import Link from "next/link";
import {
  Bookmark,
  ChevronUp,
  ExternalLink,
  FileText,
  MessageSquare,
  Share2,
  Sparkles,
  User,
  Volume2,
} from "lucide-react";

import { usePreferences } from "@/components/settings/preferences-provider";
import { formatRelativeTime } from "@/lib/format";
import type { DropWithMeta, ReactionEmoji } from "@/types/database";

interface ShortsNewsCardProps {
  drop: DropWithMeta;
  index: number;
  total: number;
  onToggleReaction: (dropId: string, emoji: ReactionEmoji) => void;
  onListenStory: (dropId: string) => void;
  onOpenTranscript: (dropId: string) => void;
}

function getDomain(url: string): string {
  try {
    return new URL(url).hostname.replace(/^www\./, "");
  } catch {
    return "source";
  }
}

function getEditorialCoverClasses(source: DropWithMeta["source"]): string {
  switch (source) {
    case "anthropic":
      return "from-amber-500/40 via-[#2B1F2E] to-[#0D1629]";
    case "reddit":
      return "from-orange-600/45 via-[#2B1A28] to-[#0D1629]";
    case "rss":
      return "from-sky-500/40 via-[#162849] to-[#0D1629]";
    case "hackernews":
      return "from-orange-500/35 via-[#172544] to-[#0D1629]";
    case "github":
      return "from-violet-600/40 via-[#162447] to-[#0D1629]";
    case "arxiv":
      return "from-rose-500/35 via-[#1E2244] to-[#0D1629]";
    case "friend":
      return "from-cyan-500/40 via-[#162847] to-[#0D1629]";
    default:
      return "from-sky-500/35 via-[#162645] to-[#0D1629]";
  }
}

function getSourceDisplayName(source: DropWithMeta["source"]): string {
  switch (source) {
    case "anthropic":
      return "ANTHROPIC";
    case "reddit":
      return "REDDIT";
    case "rss":
      return "AI NEWS";
    case "hackernews":
      return "HACKERNEWS";
    case "github":
      return "GITHUB";
    case "arxiv":
      return "ARXIV";
    default:
      return "COMMUNITY";
  }
}

function stripBulletPrefix(raw: string): string {
  return raw
    .trim()
    .replace(/^(what happened|results?|key results?|impact|why it matters)\s*:\s*/i, "")
    .trim();
}

export function ShortsNewsCard({
  drop,
  index,
  total,
  onToggleReaction,
  onListenStory,
  onOpenTranscript,
}: ShortsNewsCardProps) {
  const { preferences } = usePreferences();
  const [imgFailed, setImgFailed] = useState(false);
  const [bookmarked, setBookmarked] = useState(false);
  const [sharedFeedback, setSharedFeedback] = useState(false);

  const isLight = preferences.theme === "light";
  const isAmoled = preferences.theme === "amoled";

  const domain = getDomain(drop.url);
  const showImage =
    preferences.imageQuality !== "text-only" &&
    Boolean(drop.og_image_url && !imgFailed);

  const headlineSizeClass =
    preferences.textSize === "small"
      ? "text-[17px] leading-[1.3]"
      : preferences.textSize === "large"
      ? "text-[21px] leading-[1.32]"
      : "text-[19px] leading-[1.32]";

  const bodySizeClass =
    preferences.textSize === "small"
      ? "text-[13px] leading-[1.52]"
      : preferences.textSize === "large"
      ? "text-[16px] leading-[1.65]"
      : "text-[14.5px] leading-[1.6]";

  const visibleReactions = drop.reactions.filter(
    (r) => r.count > 0 || r.emoji === "🔥" || r.emoji === "🚀" || r.emoji === "🤯"
  );

  const handleShare = async () => {
    try {
      if (navigator.share) {
        await navigator.share({
          title: drop.title,
          text: drop.summary_bullets[0] || drop.title,
          url: drop.url,
        });
      } else {
        await navigator.clipboard.writeText(drop.url);
        setSharedFeedback(true);
        setTimeout(() => setSharedFeedback(false), 1800);
      }
    } catch {
      // User dismissed native share sheet
    }
  };

  return (
    <div
      data-drop-id={drop.id}
      className="flex h-full w-full shrink-0 snap-start snap-always flex-col px-3 pb-3 pt-2.5"
    >
      <article
        className={`flex h-full w-full flex-col overflow-hidden rounded-[22px] border transition-colors ${
          isLight
            ? "border-slate-200 bg-white text-slate-900 shadow-[0_10px_28px_rgba(15,23,42,0.08)]"
            : isAmoled
            ? "border-white/15 bg-[#090C14] text-slate-100 shadow-[0_14px_38px_rgba(0,0,0,0.85)]"
            : "border-white/[0.09] bg-[#111B30] text-slate-100 shadow-[0_14px_38px_rgba(2,6,23,0.65)]"
        }`}
      >
        {/* 1. UNCROPPED HERO ARTICLE PICTURE (respects HD / Standard / Data Saver setting) */}
        <div
          className={`relative w-full shrink-0 overflow-hidden ${
            preferences.imageQuality === "text-only"
              ? "h-28"
              : "aspect-[16/9]"
          } ${isLight ? "bg-slate-900" : "bg-[#0A1020]"}`}
        >
          {showImage ? (
            <>
              <img
                src={drop.og_image_url!}
                alt=""
                aria-hidden
                loading={preferences.imageQuality === "standard" ? "lazy" : "eager"}
                className="pointer-events-none absolute inset-0 h-full w-full scale-125 object-cover opacity-35 blur-2xl"
              />
              <img
                src={drop.og_image_url!}
                alt={drop.title}
                loading={preferences.imageQuality === "standard" ? "lazy" : "eager"}
                onError={() => setImgFailed(true)}
                className={`relative z-10 h-full w-full object-contain ${
                  preferences.imageQuality === "standard" ? "opacity-90" : ""
                }`}
              />
            </>
          ) : (
            <div
              className={`relative flex h-full w-full flex-col justify-between bg-gradient-to-br p-4 ${getEditorialCoverClasses(
                drop.source
              )}`}
            >
              <div
                aria-hidden
                className="pointer-events-none absolute inset-0 opacity-20"
                style={{
                  backgroundImage:
                    "linear-gradient(rgba(148,163,184,0.22) 1px, transparent 1px), linear-gradient(90deg, rgba(148,163,184,0.22) 1px, transparent 1px)",
                  backgroundSize: "24px 24px",
                }}
              />
              <div className="relative z-10 flex items-center gap-2">
                <span className="rounded-lg border border-white/15 bg-black/40 px-2.5 py-1 font-mono text-[10px] font-bold uppercase tracking-wider text-cyan-200 backdrop-blur-sm">
                  {getSourceDisplayName(drop.source)}
                </span>
                <span className="truncate font-mono text-xs text-slate-200/90">
                  {domain}
                </span>
              </div>
              {preferences.imageQuality !== "text-only" && (
                <p className="relative z-10 line-clamp-2 pb-2 text-base font-bold leading-snug text-white/90">
                  {drop.title}
                </p>
              )}
            </div>
          )}

          {/* Subtle bottom gradient vignette */}
          <div
            className={`pointer-events-none absolute inset-x-0 bottom-0 z-10 h-10 bg-gradient-to-t to-transparent ${
              isLight
                ? "from-white"
                : isAmoled
                ? "from-[#090C14]"
                : "from-[#111B30]"
            }`}
          />

          {/* Top-right index badge */}
          <span className="absolute right-3 top-2.5 z-20 rounded-full border border-white/15 bg-black/65 px-2.5 py-0.5 font-mono text-[10px] font-semibold text-slate-100 backdrop-blur-md">
            {index + 1} / {total}
          </span>

          {sharedFeedback && (
            <span className="absolute right-3 top-9 z-20 rounded-full bg-emerald-400 px-2.5 py-0.5 font-mono text-[10px] font-bold text-slate-950">
              Link Copied!
            </span>
          )}
        </div>

        {/* FLOATING SEAM BAR */}
        <div className="relative z-20 -mt-3.5 flex shrink-0 items-center justify-between px-4">
          {drop.submitter ? (
            <span className="inline-flex items-center gap-1.5 rounded-full border border-white/15 bg-gradient-to-r from-violet-600 to-cyan-500 px-3 py-1 text-[11px] font-bold text-white shadow-md">
              <User className="h-3 w-3" />
              {drop.submitter.display_name}
            </span>
          ) : (
            <span
              className={`inline-flex items-center gap-1.5 rounded-full border px-3 py-1 font-mono text-[10px] font-bold uppercase tracking-wider shadow-md ${
                isLight
                  ? "border-slate-200 bg-white text-blue-600"
                  : "border-cyan-400/30 bg-[#16233E] text-cyan-300"
              }`}
            >
              <Sparkles className="h-3 w-3" />
              {getSourceDisplayName(drop.source)} · {domain}
            </span>
          )}

          <div
            className={`flex items-center gap-1 rounded-full border px-1.5 py-1 shadow-md ${
              isLight
                ? "border-slate-200 bg-white"
                : "border-white/12 bg-[#16233E]"
            }`}
          >
            <button
              type="button"
              onClick={() => onListenStory(drop.id)}
              title="Listen to this story"
              aria-label="Listen to this story"
              className={`flex h-7 w-7 items-center justify-center rounded-full transition ${
                isLight
                  ? "text-blue-600 hover:bg-blue-50"
                  : "text-cyan-300 hover:bg-cyan-400/20"
              }`}
            >
              <Volume2 className="h-3.5 w-3.5" />
            </button>
            <button
              type="button"
              onClick={() => setBookmarked((b) => !b)}
              title={bookmarked ? "Saved" : "Save story"}
              aria-label="Bookmark story"
              className={`flex h-7 w-7 items-center justify-center rounded-full transition ${
                bookmarked
                  ? "text-amber-500"
                  : isLight
                  ? "text-slate-600 hover:bg-slate-100"
                  : "text-slate-300 hover:bg-white/10 hover:text-white"
              }`}
            >
              <Bookmark
                className={`h-3.5 w-3.5 ${bookmarked ? "fill-current" : ""}`}
              />
            </button>
            <button
              type="button"
              onClick={handleShare}
              title="Share link"
              aria-label="Share link"
              className={`flex h-7 w-7 items-center justify-center rounded-full transition ${
                isLight
                  ? "text-slate-600 hover:bg-slate-100"
                  : "text-slate-300 hover:bg-white/10 hover:text-white"
              }`}
            >
              <Share2 className="h-3.5 w-3.5" />
            </button>
          </div>
        </div>

        {/* 2. READABLE EDITORIAL SUMMARY BODY */}
        <div className="flex min-h-0 flex-1 flex-col justify-between px-4 pb-3 pt-3">
          <div className="min-h-0 flex-1 overflow-y-auto pr-1">
            <h2
              className={`font-bold tracking-tight ${headlineSizeClass} ${
                isLight ? "text-slate-900" : "text-white"
              }`}
            >
              {drop.title}
            </h2>

            <ul
              className={`mt-3 space-y-2.5 ${bodySizeClass} ${
                isLight ? "text-slate-700" : "text-slate-200"
              }`}
            >
              {drop.summary_bullets.slice(0, 3).map((bullet, idx) => (
                <li key={idx} className="flex items-start gap-2.5">
                  <span
                    className={`mt-[9px] h-1.5 w-1.5 shrink-0 rounded-full ${
                      isLight ? "bg-blue-500" : "bg-cyan-400"
                    }`}
                  />
                  <span>{stripBulletPrefix(bullet)}</span>
                </li>
              ))}
            </ul>

            {drop.squad_note && (
              <p
                className={`mt-3 rounded-xl border-l-2 border-violet-400 px-3 py-2 text-[13px] italic leading-relaxed ${
                  isLight
                    ? "bg-violet-50 text-violet-900"
                    : "bg-violet-500/10 text-violet-100"
                }`}
              >
                &ldquo;{drop.squad_note}&rdquo;
              </p>
            )}

            {/* Byline & Tags */}
            <div className="mt-3.5 flex flex-wrap items-center justify-between gap-2">
              <div className="flex flex-wrap gap-1.5">
                {drop.tags.slice(0, 3).map((tag) => (
                  <span
                    key={tag}
                    className={`rounded-md border px-2 py-0.5 font-mono text-[10.5px] font-semibold ${
                      isLight
                        ? "border-blue-200 bg-blue-50 text-blue-700"
                        : "border-cyan-400/20 bg-[#182849] text-cyan-300"
                    }`}
                  >
                    #{tag}
                  </span>
                ))}
              </div>
              <span
                className={`font-mono text-[11px] ${
                  isLight ? "text-slate-500" : "text-slate-400"
                }`}
              >
                {formatRelativeTime(drop.published_at ?? drop.created_at)}
              </span>
            </div>
          </div>

          {/* Interactive Reactions + Transcript + Chat */}
          <div
            className={`mt-3 flex items-center justify-between gap-2 border-t pt-3 ${
              isLight ? "border-slate-200" : "border-white/[0.07]"
            }`}
          >
            <div className="flex items-center gap-1.5">
              {visibleReactions.slice(0, 3).map((reaction) => (
                <button
                  key={reaction.emoji}
                  type="button"
                  onClick={() => onToggleReaction(drop.id, reaction.emoji)}
                  className={`inline-flex items-center gap-1 rounded-full border px-2.5 py-1 text-xs font-semibold transition active:scale-95 ${
                    reaction.reactedByMe
                      ? isLight
                        ? "border-blue-500 bg-blue-50 text-blue-700"
                        : "border-cyan-400/60 bg-cyan-500/20 text-white"
                      : isLight
                      ? "border-slate-200 bg-slate-50 text-slate-700 hover:border-slate-300"
                      : "border-white/10 bg-white/[0.04] text-slate-200 hover:border-white/25"
                  }`}
                >
                  <span>{reaction.emoji}</span>
                  <span className="font-mono text-[11px]">{reaction.count}</span>
                </button>
              ))}
            </div>

            <div className="flex items-center gap-1.5">
              <button
                type="button"
                onClick={() => onOpenTranscript(drop.id)}
                className={`inline-flex items-center gap-1 rounded-full border px-2.5 py-1 font-mono text-[11px] font-semibold transition ${
                  isLight
                    ? "border-blue-200 bg-blue-50 text-blue-700 hover:bg-blue-100"
                    : "border-cyan-400/30 bg-cyan-500/12 text-cyan-200 hover:bg-cyan-500/20"
                }`}
              >
                <FileText className="h-3 w-3" />
                Transcript
              </button>
              <Link
                href={`/drop/${drop.id}`}
                className={`inline-flex items-center gap-1 rounded-full border px-2.5 py-1 text-xs font-medium ${
                  isLight
                    ? "border-slate-200 bg-slate-50 text-slate-700 hover:border-blue-300"
                    : "border-white/12 bg-white/[0.05] text-slate-200 hover:border-cyan-400/40"
                }`}
              >
                <MessageSquare className="h-3.5 w-3.5 opacity-70" />
                {drop.comment_count}
              </Link>
            </div>
          </div>
        </div>

        {/* 3. FULL STORY FOOTER */}
        <div
          className={`relative shrink-0 overflow-hidden border-t px-4 py-3 ${
            isLight
              ? "border-slate-200 bg-slate-100"
              : isAmoled
              ? "border-white/10 bg-[#101522]"
              : "border-white/[0.08] bg-[#16233E]"
          }`}
        >
          {showImage && !isLight && (
            <img
              src={drop.og_image_url!}
              alt=""
              aria-hidden
              className="pointer-events-none absolute inset-0 h-full w-full scale-125 object-cover opacity-20 blur-xl"
            />
          )}
          <div className="relative z-10 flex items-center justify-between gap-3">
            <a
              href={drop.url}
              target="_blank"
              rel="noopener noreferrer"
              className="group min-w-0 flex-1"
            >
              <p
                className={`flex items-center gap-1.5 text-[13px] font-semibold transition ${
                  isLight
                    ? "text-slate-900 group-hover:text-blue-600"
                    : "text-white group-hover:text-cyan-300"
                }`}
              >
                <span className="truncate">Read full story</span>
                <ExternalLink
                  className={`h-3.5 w-3.5 shrink-0 ${
                    isLight ? "text-blue-600" : "text-cyan-400"
                  }`}
                />
              </p>
              <p
                className={`truncate font-mono text-[11px] ${
                  isLight ? "text-slate-500" : "text-slate-300/80"
                }`}
              >
                {domain}
              </p>
            </a>

            {index === 0 && total > 1 && (
              <span
                className={`hidden items-center gap-1 text-[10px] sm:inline-flex ${
                  isLight ? "text-slate-500" : "text-slate-300/80"
                }`}
              >
                <ChevronUp className="h-3 w-3 animate-bounce text-cyan-500" />
                Swipe
              </span>
            )}

            <Link
              href={`/drop/${drop.id}`}
              className={`shrink-0 rounded-full border px-3.5 py-1.5 text-xs font-semibold transition ${
                isLight
                  ? "border-blue-500/30 bg-white text-blue-600 shadow-sm hover:bg-blue-50"
                  : "border-cyan-400/35 bg-black/35 text-cyan-200 backdrop-blur-md hover:border-cyan-300 hover:text-white"
              }`}
            >
              Squad Chat
            </Link>
          </div>
        </div>
      </article>
    </div>
  );
}
