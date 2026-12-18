"use client";

import { useMemo, useState } from "react";
import Link from "next/link";
import { useSession } from "next-auth/react";
import {
  ArrowRight,
  Bookmark,
  BookOpen,
  Headphones,
  Search,
  Share2,
  Sparkles,
  Trash2,
  X,
} from "lucide-react";

import { AudioBriefingPlayer } from "@/components/pwa/audio-briefing-player";
import {
  useBookmarks,
  type SavedDropEntry,
} from "@/components/pwa/bookmarks-provider";
import { SectionGuideTip } from "@/components/pwa/section-guide-tip";
import { SignInPromptDialog } from "@/components/pwa/sign-in-prompt-dialog";
import { usePreferences } from "@/components/settings/preferences-provider";
import { formatRelativeTime } from "@/lib/format";
import { buildPostShareText } from "@/lib/share-copy";
import type { DropSource, DropWithMeta } from "@/types/database";

function getSourceLabel(source: DropSource): string {
  switch (source) {
    case "arxiv":
      return "Papers";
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
    default:
      return "Community";
  }
}

function getSourceGradient(source: DropSource): string {
  switch (source) {
    case "arxiv":
      return "from-emerald-600 via-teal-700 to-slate-900";
    case "anthropic":
      return "from-amber-600 via-orange-700 to-slate-900";
    case "github":
      return "from-violet-600 via-indigo-700 to-slate-900";
    case "hackernews":
      return "from-orange-500 via-amber-700 to-slate-900";
    case "reddit":
      return "from-rose-600 via-orange-700 to-slate-900";
    default:
      return "from-indigo-600 via-blue-700 to-slate-900";
  }
}

function buildSnippet(drop: DropWithMeta): string {
  return drop.summary_bullets
    .slice(0, 2)
    .map((b) =>
      b
        .trim()
        .replace(
          /^(what happened|results?|key results?|impact|why it matters)\s*:\s*/i,
          ""
        )
        .trim()
    )
    .filter(Boolean)
    .join(" ");
}

export function SavedDropsClient() {
  const { data: session, status: sessionStatus } = useSession();
  const { savedDrops, removeBookmark } = useBookmarks();
  const { preferences } = usePreferences();
  const isLight = preferences.theme === "light";
  const isAmoled = preferences.theme === "amoled";

  const [query, setQuery] = useState("");
  const [selectedSource, setSelectedSource] = useState<string>("all");
  const [copiedId, setCopiedId] = useState<string | null>(null);
  const [audioOpen, setAudioOpen] = useState(false);
  const [audioDropId, setAudioDropId] = useState<string | undefined>(undefined);
  const [autoPlaySignal, setAutoPlaySignal] = useState(0);
  const [signInPromptOpen, setSignInPromptOpen] = useState(false);

  const availableSources = useMemo(() => {
    const counts = new Map<DropSource, number>();
    for (const entry of savedDrops) {
      counts.set(entry.drop.source, (counts.get(entry.drop.source) ?? 0) + 1);
    }
    return Array.from(counts.entries());
  }, [savedDrops]);

  const filtered = useMemo(() => {
    const q = query.trim().toLowerCase();
    return savedDrops.filter(({ drop }) => {
      if (selectedSource !== "all" && drop.source !== selectedSource) {
        return false;
      }
      if (!q) return true;
      const haystack = `${drop.title} ${drop.summary_bullets.join(" ")} ${drop.tags.join(" ")}`.toLowerCase();
      return haystack.includes(q);
    });
  }, [query, savedDrops, selectedSource]);

  const estimatedMinutes = Math.max(1, Math.ceil(savedDrops.length * 0.75));
  const showSpotlight =
    filtered.length > 0 && !query.trim() && selectedSource === "all";
  const spotlightEntry: SavedDropEntry | null = showSpotlight ? filtered[0] : null;
  const shelfEntries = showSpotlight ? filtered.slice(1) : filtered;

  const handleShareDrop = async (drop: DropWithMeta) => {
    const appUrl = `${window.location.origin}/drop/${drop.id}`;
    try {
      if (navigator.share) {
        await navigator.share({
          title: drop.title,
          text: buildPostShareText(drop.title, appUrl, false),
          url: appUrl,
        });
      } else {
        await navigator.clipboard.writeText(
          buildPostShareText(drop.title, appUrl, true)
        );
        setCopiedId(drop.id);
        setTimeout(() => setCopiedId(null), 1800);
      }
    } catch {
      // Share dismissed
    }
  };

  const handleListenDrop = (dropId: string) => {
    if (sessionStatus !== "loading" && !session?.user) {
      setSignInPromptOpen(true);
      return;
    }
    setAudioDropId(dropId);
    setAudioOpen(true);
    setAutoPlaySignal((n) => n + 1);
  };

  const cardSurface = isLight
    ? "border-slate-200/90 bg-white shadow-[0_6px_20px_rgba(15,23,42,0.05)]"
    : isAmoled
    ? "border-white/10 bg-[#0B0B0C]"
    : "border-white/[0.08] bg-[#111A2E]";

  return (
    <div className="space-y-4 pb-6">
      {/* Editorial Header */}
      <div className="flex items-end justify-between gap-2">
        <div>
          <h1
            className={`text-[22px] font-extrabold tracking-tight ${
              isLight ? "text-slate-900" : "text-white"
            }`}
          >
            Saved
          </h1>
          <p
            className={`mt-0.5 text-xs font-medium ${
              isLight ? "text-slate-500" : "text-slate-400"
            }`}
          >
            {savedDrops.length === 0
              ? "Your personal tech reading vault"
              : `${savedDrops.length} ${
                  savedDrops.length === 1 ? "story" : "stories"
                } · ~${estimatedMinutes} min read`}
          </p>
        </div>

        {savedDrops.length > 0 && (
          <span
            className={`inline-flex items-center gap-1.5 rounded-full border px-2.5 py-1 text-[11px] font-bold ${
              isLight
                ? "border-amber-200 bg-amber-50 text-amber-700"
                : "border-amber-400/25 bg-amber-500/10 text-amber-300"
            }`}
          >
            <Bookmark className="h-3 w-3 fill-current" />
            {savedDrops.length}
          </span>
        )}
      </div>

      <SectionGuideTip
        sectionKey="saved"
        title="How Saved Vault Works"
        tips={[
          "Tap the bookmark icon on any short to keep it here for offline reading.",
          "Search by keyword or filter by source, then tap Listen or Read anytime.",
        ]}
      />

      {savedDrops.length === 0 ? (
        /* Creative Empty Vault State */
        <div
          className={`mt-6 flex flex-col items-center rounded-[26px] border px-6 py-12 text-center ${cardSurface}`}
        >
          <div className="relative mb-5 flex h-24 w-28 items-center justify-center">
            <div
              className={`absolute h-16 w-20 -rotate-6 rounded-2xl border ${
                isLight
                  ? "border-slate-200 bg-slate-100"
                  : "border-white/10 bg-white/[0.04]"
              }`}
            />
            <div
              className={`absolute h-16 w-20 rotate-6 rounded-2xl border ${
                isLight
                  ? "border-indigo-200 bg-indigo-50"
                  : "border-sky-400/20 bg-sky-500/10"
              }`}
            />
            <div className="animate-dd-float relative z-10 flex h-14 w-14 items-center justify-center rounded-2xl bg-gradient-to-tr from-[#6366F1] via-[#3B82F6] to-[#38BDF8] text-white shadow-[0_12px_28px_rgba(79,70,229,0.32)]">
              <Bookmark className="h-6 w-6 fill-current" />
            </div>
          </div>

          <h2
            className={`text-lg font-bold tracking-tight ${
              isLight ? "text-slate-900" : "text-white"
            }`}
          >
            Your reading vault is empty
          </h2>
          <p
            className={`mt-1.5 max-w-[260px] text-xs leading-relaxed ${
              isLight ? "text-slate-500" : "text-slate-400"
            }`}
          >
            Tap the bookmark icon on any short to keep great stories and papers for later.
          </p>

          <Link
            href="/"
            className="mt-6 inline-flex items-center gap-2 rounded-full bg-gradient-to-r from-[#6366F1] via-[#4F46E5] to-[#3B82F6] px-5 py-2.5 text-xs font-bold text-white shadow-[0_8px_22px_rgba(79,70,229,0.28)] transition hover:brightness-105 active:scale-95"
          >
            <span>Explore Feed</span>
            <ArrowRight className="h-3.5 w-3.5" />
          </Link>
        </div>
      ) : (
        <>
          {/* Search + Dynamic Source Filter Strip */}
          <div className="space-y-2.5">
            <div
              className={`flex items-center gap-2 rounded-2xl border px-3.5 py-2.5 transition ${
                isLight
                  ? "border-slate-200 bg-white focus-within:border-indigo-400"
                  : isAmoled
                  ? "border-white/12 bg-[#0B0B0C] focus-within:border-sky-400/50"
                  : "border-white/10 bg-[#111A2E] focus-within:border-sky-400/50"
              }`}
            >
              <Search
                className={`h-4 w-4 shrink-0 ${
                  isLight ? "text-slate-400" : "text-slate-500"
                }`}
              />
              <input
                type="text"
                value={query}
                onChange={(e) => setQuery(e.target.value)}
                placeholder="Search saved drops..."
                className={`w-full bg-transparent text-xs font-medium focus:outline-none ${
                  isLight
                    ? "text-slate-900 placeholder:text-slate-400"
                    : "text-white placeholder:text-slate-500"
                }`}
              />
              {query && (
                <button
                  type="button"
                  onClick={() => setQuery("")}
                  aria-label="Clear search"
                  className="text-slate-400 hover:text-slate-600"
                >
                  <X className="h-3.5 w-3.5" />
                </button>
              )}
            </div>

            {availableSources.length > 1 && (
              <div className="flex items-center gap-1.5 overflow-x-auto pb-0.5 no-scrollbar">
                <button
                  type="button"
                  onClick={() => setSelectedSource("all")}
                  className={`shrink-0 rounded-full px-3 py-1 text-[11px] font-semibold transition ${
                    selectedSource === "all"
                      ? isLight
                        ? "bg-slate-900 text-white"
                        : "bg-sky-500 text-white"
                      : isLight
                      ? "border border-slate-200 bg-white text-slate-600"
                      : "border border-white/10 bg-white/[0.04] text-slate-300"
                  }`}
                >
                  All ({savedDrops.length})
                </button>
                {availableSources.map(([src, count]) => (
                  <button
                    key={src}
                    type="button"
                    onClick={() => setSelectedSource(src)}
                    className={`shrink-0 rounded-full px-3 py-1 text-[11px] font-semibold transition ${
                      selectedSource === src
                        ? isLight
                          ? "bg-slate-900 text-white"
                          : "bg-sky-500 text-white"
                        : isLight
                        ? "border border-slate-200 bg-white text-slate-600"
                        : "border border-white/10 bg-white/[0.04] text-slate-300"
                    }`}
                  >
                    {getSourceLabel(src)} ({count})
                  </button>
                ))}
              </div>
            )}
          </div>

          {/* Latest Save Magazine Spotlight Card */}
          {spotlightEntry && (
            <article className="group relative overflow-hidden rounded-[26px] bg-slate-950 text-white shadow-[0_14px_34px_rgba(15,23,42,0.18)]">
              <div className="relative h-56 w-full overflow-hidden">
                {spotlightEntry.drop.og_image_url ? (
                  <img
                    src={spotlightEntry.drop.og_image_url}
                    alt={spotlightEntry.drop.title}
                    className="h-full w-full object-cover transition duration-500 group-hover:scale-[1.03]"
                  />
                ) : (
                  <div
                    className={`h-full w-full bg-gradient-to-br ${getSourceGradient(
                      spotlightEntry.drop.source
                    )}`}
                  />
                )}
                <div className="absolute inset-0 bg-gradient-to-t from-black/90 via-black/45 to-black/20" />

                <div className="absolute inset-x-4 top-3.5 flex items-center justify-between">
                  <span className="inline-flex items-center gap-1 rounded-full border border-white/20 bg-black/45 px-2.5 py-1 text-[10px] font-bold uppercase tracking-wider text-amber-300 backdrop-blur-md">
                    <Sparkles className="h-3 w-3" />
                    Latest Save · {getSourceLabel(spotlightEntry.drop.source)}
                  </span>
                  <button
                    type="button"
                    onClick={() => removeBookmark(spotlightEntry.drop.id)}
                    aria-label="Remove from saved"
                    className="flex h-8 w-8 items-center justify-center rounded-full border border-white/20 bg-black/45 text-amber-300 backdrop-blur-md transition hover:bg-black/70"
                  >
                    <Bookmark className="h-3.5 w-3.5 fill-current" />
                  </button>
                </div>

                <div className="absolute inset-x-4 bottom-4">
                  <Link href={`/drop/${spotlightEntry.drop.id}`}>
                    <h2 className="line-clamp-2 text-[17px] font-bold leading-snug tracking-tight text-white">
                      {spotlightEntry.drop.title}
                    </h2>
                    <p className="mt-1 line-clamp-2 text-xs leading-relaxed text-slate-200/90">
                      {buildSnippet(spotlightEntry.drop)}
                    </p>
                  </Link>

                  <div className="mt-3 flex items-center gap-2">
                    <Link
                      href={`/drop/${spotlightEntry.drop.id}`}
                      className="inline-flex items-center gap-1.5 rounded-full bg-white px-3.5 py-1.5 text-[11px] font-bold text-slate-950 transition active:scale-95"
                    >
                      <BookOpen className="h-3.5 w-3.5" />
                      Open Story
                    </Link>
                    <button
                      type="button"
                      onClick={() => handleListenDrop(spotlightEntry.drop.id)}
                      className="inline-flex items-center gap-1.5 rounded-full border border-white/25 bg-white/15 px-3 py-1.5 text-[11px] font-semibold text-white backdrop-blur-md transition hover:bg-white/25"
                    >
                      <Headphones className="h-3.5 w-3.5" />
                      Listen
                    </button>
                    <button
                      type="button"
                      onClick={() => void handleShareDrop(spotlightEntry.drop)}
                      aria-label="Share Daily Drop story"
                      className="ml-auto flex h-8 w-8 items-center justify-center rounded-full border border-white/25 bg-white/15 text-white backdrop-blur-md transition hover:bg-white/25"
                    >
                      <Share2 className="h-3.5 w-3.5" />
                    </button>
                  </div>
                  {copiedId === spotlightEntry.drop.id && (
                    <span className="mt-1.5 inline-block text-[10px] font-semibold text-emerald-300">
                      Daily Drop link copied!
                    </span>
                  )}
                </div>
              </div>
            </article>
          )}

          {/* Reading Shelf Cards */}
          {shelfEntries.length === 0 && !spotlightEntry ? (
            <div className="py-10 text-center">
              <p
                className={`text-xs font-medium ${
                  isLight ? "text-slate-500" : "text-slate-400"
                }`}
              >
                No saved stories match &ldquo;{query}&rdquo;.
              </p>
            </div>
          ) : (
            <div className="space-y-3">
              {shelfEntries.map(({ drop, savedAt }) => (
                <article
                  key={drop.id}
                  className={`overflow-hidden rounded-[20px] border p-3.5 transition ${cardSurface}`}
                >
                  <div className="flex gap-3">
                    <Link
                      href={`/drop/${drop.id}`}
                      className="h-20 w-20 shrink-0 overflow-hidden rounded-2xl bg-slate-900"
                    >
                      {drop.og_image_url ? (
                        <img
                          src={drop.og_image_url}
                          alt={drop.title}
                          className="h-full w-full object-cover"
                        />
                      ) : (
                        <div
                          className={`flex h-full w-full items-center justify-center bg-gradient-to-br text-sm font-extrabold text-white ${getSourceGradient(
                            drop.source
                          )}`}
                        >
                          {getSourceLabel(drop.source).slice(0, 2).toUpperCase()}
                        </div>
                      )}
                    </Link>

                    <div className="min-w-0 flex-1">
                      <div className="flex items-center justify-between gap-2">
                        <span
                          className={`text-[10.5px] font-bold uppercase tracking-wider ${
                            isLight ? "text-indigo-600" : "text-sky-400"
                          }`}
                        >
                          {getSourceLabel(drop.source)} · Saved{" "}
                          {formatRelativeTime(savedAt)}
                        </span>
                      </div>

                      <Link href={`/drop/${drop.id}`}>
                        <h3
                          className={`mt-1 line-clamp-2 text-[14px] font-bold leading-snug ${
                            isLight ? "text-slate-900" : "text-white"
                          }`}
                        >
                          {drop.title}
                        </h3>
                        <p
                          className={`mt-1 line-clamp-2 text-xs leading-relaxed ${
                            isLight ? "text-slate-500" : "text-slate-400"
                          }`}
                        >
                          {buildSnippet(drop)}
                        </p>
                      </Link>
                    </div>
                  </div>

                  <div
                    className={`mt-3 flex items-center justify-between border-t pt-2.5 ${
                      isLight ? "border-slate-100" : "border-white/[0.06]"
                    }`}
                  >
                    <div className="flex items-center gap-2">
                      <Link
                        href={`/drop/${drop.id}`}
                        className={`inline-flex items-center gap-1 rounded-full px-3 py-1 text-[11px] font-bold transition ${
                          isLight
                            ? "bg-slate-900 text-white hover:bg-slate-800"
                            : "bg-white text-slate-950 hover:bg-slate-200"
                        }`}
                      >
                        Read
                      </Link>
                      <button
                        type="button"
                        onClick={() => handleListenDrop(drop.id)}
                        className={`inline-flex items-center gap-1 rounded-full border px-2.5 py-1 text-[11px] font-semibold transition ${
                          isLight
                            ? "border-slate-200 bg-slate-50 text-slate-700 hover:border-indigo-300"
                            : "border-white/10 bg-white/[0.04] text-slate-200 hover:border-sky-400/40"
                        }`}
                      >
                        <Headphones className="h-3 w-3" />
                        Listen
                      </button>
                    </div>

                    <div className="flex items-center gap-1">
                      {copiedId === drop.id && (
                        <span className="mr-1 text-[10px] font-semibold text-emerald-500">
                          Copied!
                        </span>
                      )}
                      <button
                        type="button"
                        onClick={() => void handleShareDrop(drop)}
                        aria-label="Share story"
                        className={`flex h-7 w-7 items-center justify-center rounded-full transition ${
                          isLight
                            ? "text-slate-500 hover:bg-slate-100 hover:text-slate-900"
                            : "text-slate-400 hover:bg-white/10 hover:text-white"
                        }`}
                      >
                        <Share2 className="h-3.5 w-3.5" />
                      </button>
                      <button
                        type="button"
                        onClick={() => removeBookmark(drop.id)}
                        aria-label="Remove bookmark"
                        className={`flex h-7 w-7 items-center justify-center rounded-full transition ${
                          isLight
                            ? "text-slate-400 hover:bg-rose-50 hover:text-rose-600"
                            : "text-slate-500 hover:bg-rose-500/15 hover:text-rose-400"
                        }`}
                      >
                        <Trash2 className="h-3.5 w-3.5" />
                      </button>
                    </div>
                  </div>
                </article>
              ))}
            </div>
          )}
        </>
      )}

      <AudioBriefingPlayer
        drops={savedDrops.map((entry) => entry.drop)}
        open={audioOpen}
        mode="single"
        singleDropId={audioDropId}
        autoPlaySignal={autoPlaySignal}
        onClose={() => setAudioOpen(false)}
      />

      <SignInPromptDialog
        open={signInPromptOpen}
        onClose={() => setSignInPromptOpen(false)}
        callbackPath="/saved"
      />
    </div>
  );
}
