"use client";

import { useCallback, useEffect, useRef, useState } from "react";
import Link from "next/link";
import { useRouter } from "next/navigation";
import { useSession } from "next-auth/react";
import {
  ArrowUp,
  CheckCircle2,
  Headphones,
  Loader2,
  RefreshCw,
  Volume2,
} from "lucide-react";

import { AudioBriefingPlayer } from "@/components/pwa/audio-briefing-player";
import { ShortsNewsCard } from "@/components/pwa/shorts-news-card";
import { usePreferences } from "@/components/settings/preferences-provider";
import type { AudioBriefingMode } from "@/lib/audio-briefing";
import { createBrowserSupabaseClient } from "@/lib/supabase/client";
import type { DropSource, DropWithMeta, ReactionEmoji } from "@/types/database";

interface FeedClientProps {
  initialDrops: DropWithMeta[];
  initialHasMore: boolean;
  demoMode: boolean;
}

interface DropsPageResponse {
  drops: DropWithMeta[];
  hasMore: boolean;
  nextOffset: number;
}

type CategoryTab = "all" | DropSource;

const PAGE_SIZE = 5;

const CATEGORY_TABS: Array<{ id: CategoryTab; label: string }> = [
  { id: "all", label: "My Feed" },
  { id: "anthropic", label: "Anthropic" },
  { id: "reddit", label: "Reddit" },
  { id: "rss", label: "AI News" },
  { id: "hackernews", label: "HackerNews" },
  { id: "github", label: "GitHub" },
  { id: "arxiv", label: "arXiv" },
  { id: "friend", label: "Community" },
];

function buildDropsUrl(category: CategoryTab, offset: number, limit = PAGE_SIZE): string {
  const params = new URLSearchParams({
    limit: String(limit),
    offset: String(offset),
  });
  if (category !== "all") {
    params.set("source", category);
  }
  return `/api/drops?${params.toString()}`;
}

export function FeedClient({
  initialDrops,
  initialHasMore,
  demoMode,
}: FeedClientProps) {
  const router = useRouter();
  const { data: session, status: sessionStatus } = useSession();
  const { preferences } = usePreferences();
  const isLight = preferences.theme === "light";
  const isAmoled = preferences.theme === "amoled";

  const [drops, setDrops] = useState<DropWithMeta[]>(initialDrops);
  const [hasMore, setHasMore] = useState(initialHasMore);
  const [loadingMore, setLoadingMore] = useState(false);
  const [switchingCategory, setSwitchingCategory] = useState(false);
  const [refreshing, setRefreshing] = useState(false);
  const [activeCategory, setActiveCategory] = useState<CategoryTab>("all");
  const [authNotice, setAuthNotice] = useState<string | null>(null);

  // Audio Briefing + Live Transcript state
  const [audioOpen, setAudioOpen] = useState(false);
  const [audioMode, setAudioMode] = useState<AudioBriefingMode>("top5");
  const [singleDropId, setSingleDropId] = useState<string | undefined>(undefined);
  const [autoPlaySignal, setAutoPlaySignal] = useState(0);

  const deckRef = useRef<HTMLDivElement | null>(null);
  const nextOffsetRef = useRef<number>(initialDrops.length);
  const loadingMoreRef = useRef<boolean>(false);
  const activeCategoryRef = useRef<CategoryTab>("all");

  const fetchFirstPage = useCallback(async (category: CategoryTab, scrollTop = false) => {
    const response = await fetch(buildDropsUrl(category, 0), { cache: "no-store" });
    if (!response.ok) return;
    const data = (await response.json()) as DropsPageResponse;
    if (activeCategoryRef.current !== category) return;
    setDrops(data.drops);
    setHasMore(data.hasMore);
    nextOffsetRef.current = data.nextOffset;
    if (scrollTop) {
      deckRef.current?.scrollTo({ top: 0, behavior: "smooth" });
    }
  }, []);

  const loadMoreDrops = useCallback(async () => {
    if (loadingMoreRef.current || !hasMore) return;
    const category = activeCategoryRef.current;
    loadingMoreRef.current = true;
    setLoadingMore(true);
    try {
      const response = await fetch(buildDropsUrl(category, nextOffsetRef.current), {
        cache: "no-store",
      });
      if (!response.ok) return;
      const data = (await response.json()) as DropsPageResponse;
      if (activeCategoryRef.current !== category) return;

      setDrops((prev) => {
        const seen = new Set(prev.map((item) => item.id));
        const uniqueNext = data.drops.filter((item) => !seen.has(item.id));
        return [...prev, ...uniqueNext];
      });
      setHasMore(data.hasMore);
      nextOffsetRef.current = data.nextOffset;
    } finally {
      loadingMoreRef.current = false;
      setLoadingMore(false);
    }
  }, [hasMore]);

  // Instagram-style on-demand fetch: preload the next batch as soon as user gets within 2 cards of the end
  const handleDeckScroll = useCallback(() => {
    const el = deckRef.current;
    if (!el || !hasMore || loadingMoreRef.current) return;
    const cardHeight = el.clientHeight || 600;
    const remainingPx = el.scrollHeight - el.scrollTop - cardHeight;
    if (remainingPx <= cardHeight * 1.6) {
      void loadMoreDrops();
    }
  }, [hasMore, loadMoreDrops]);

  // Realtime sync: when a new story is published or reactions update, refresh the currently loaded window
  useEffect(() => {
    if (demoMode) return;
    const supabase = createBrowserSupabaseClient();
    if (!supabase) return;

    const refreshCurrentWindow = async () => {
      const count = Math.max(PAGE_SIZE, nextOffsetRef.current);
      const category = activeCategoryRef.current;
      const response = await fetch(buildDropsUrl(category, 0, Math.min(20, count)), {
        cache: "no-store",
      });
      if (!response.ok) return;
      const data = (await response.json()) as DropsPageResponse;
      if (activeCategoryRef.current !== category) return;
      setDrops(data.drops);
      setHasMore(data.hasMore);
      nextOffsetRef.current = data.nextOffset;
    };

    const channel = supabase
      .channel("daily-drop-feed")
      .on(
        "postgres_changes",
        { event: "*", schema: "public", table: "drops" },
        () => void refreshCurrentWindow()
      )
      .on(
        "postgres_changes",
        { event: "*", schema: "public", table: "reactions" },
        () => void refreshCurrentWindow()
      )
      .subscribe();

    return () => {
      void supabase.removeChannel(channel);
    };
  }, [demoMode]);

  const handleSelectCategory = async (category: CategoryTab) => {
    if (category === activeCategory) {
      deckRef.current?.scrollTo({ top: 0, behavior: "smooth" });
      return;
    }
    activeCategoryRef.current = category;
    setActiveCategory(category);
    setSwitchingCategory(true);
    try {
      await fetchFirstPage(category, true);
    } finally {
      setSwitchingCategory(false);
    }
  };

  const handleToggleReaction = async (dropId: string, emoji: ReactionEmoji) => {
    if (sessionStatus !== "loading" && !session?.user) {
      router.push("/login?next=/");
      return;
    }

    setAuthNotice(null);

    setDrops((prev) =>
      prev.map((drop) => {
        if (drop.id !== dropId) return drop;
        return {
          ...drop,
          reactions: drop.reactions.map((r) => {
            if (r.emoji !== emoji) return r;
            const nextReacted = !r.reactedByMe;
            return {
              ...r,
              reactedByMe: nextReacted,
              count: Math.max(0, r.count + (nextReacted ? 1 : -1)),
            };
          }),
        };
      })
    );

    const response = await fetch("/api/reactions", {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({ dropId, emoji }),
    });

    if (response.status === 401) {
      router.push("/login?next=/");
      return;
    }

    if (response.ok) {
      const data = (await response.json()) as {
        reactions: DropWithMeta["reactions"];
      };
      setDrops((prev) =>
        prev.map((drop) =>
          drop.id === dropId ? { ...drop, reactions: data.reactions } : drop
        )
      );
    }
  };

  const handleRefreshLatest = async () => {
    setRefreshing(true);
    try {
      await fetchFirstPage(activeCategoryRef.current, true);
    } finally {
      setRefreshing(false);
    }
  };

  const openAudioBriefing = (
    mode: AudioBriefingMode,
    targetDropId?: string,
    autoPlay = true
  ) => {
    setAudioMode(mode);
    setSingleDropId(targetDropId);
    setAudioOpen(true);
    if (autoPlay) {
      setAutoPlaySignal((n) => n + 1);
    }
  };

  const scrollToDrop = (dropId: string) => {
    const target = deckRef.current?.querySelector(`[data-drop-id="${dropId}"]`);
    target?.scrollIntoView({ behavior: "smooth", block: "start" });
  };

  return (
    <div className="flex h-[calc(100dvh-122px)] flex-col overflow-hidden">
      {/* Clean Sticky Audio & Category Filter Strip */}
      <div
        className={`relative shrink-0 border-b transition-colors ${
          isLight
            ? "border-slate-200 bg-white"
            : isAmoled
            ? "border-white/[0.08] bg-black"
            : "border-white/[0.06] bg-[#090F1E]"
        }`}
      >
        <div className="flex items-center gap-1.5 overflow-x-auto px-3 py-2 pr-8 no-scrollbar">
          <button
            type="button"
            onClick={() => openAudioBriefing("top5", undefined, true)}
            className="cta-gradient inline-flex shrink-0 items-center gap-1.5 rounded-full px-3 py-1.5 text-[11px] font-extrabold text-slate-950 shadow-glow transition hover:brightness-110 active:scale-95"
          >
            <Headphones className="h-3.5 w-3.5" />
            Top 5 Audio
          </button>

          <button
            type="button"
            onClick={() => openAudioBriefing("full", undefined, true)}
            className={`inline-flex shrink-0 items-center gap-1 rounded-full border px-2.5 py-1.5 text-[11px] font-semibold transition ${
              isLight
                ? "border-blue-200 bg-blue-50 text-blue-700 hover:bg-blue-100"
                : "border-cyan-400/35 bg-cyan-500/15 text-cyan-200 hover:bg-cyan-500/25"
            }`}
          >
            <Volume2 className="h-3.5 w-3.5" />
            Full Feed
          </button>

          <button
            type="button"
            disabled={refreshing}
            onClick={() => void handleRefreshLatest()}
            title="Check for newest stories"
            aria-label="Refresh latest news"
            className={`inline-flex h-7 w-7 shrink-0 items-center justify-center rounded-full border transition ${
              isLight
                ? "border-slate-200 bg-slate-50 text-slate-600 hover:border-blue-300 hover:text-blue-600"
                : "border-white/12 bg-white/[0.05] text-slate-300 hover:border-cyan-400/40 hover:text-cyan-200"
            }`}
          >
            <RefreshCw
              className={`h-3.5 w-3.5 ${refreshing ? "animate-spin" : ""}`}
            />
          </button>

          <div
            className={`mx-0.5 h-4 w-[1px] shrink-0 ${
              isLight ? "bg-slate-200" : "bg-white/10"
            }`}
          />

          {CATEGORY_TABS.map((tab) => (
            <button
              key={tab.id}
              type="button"
              onClick={() => void handleSelectCategory(tab.id)}
              className={`shrink-0 rounded-full px-3 py-1.5 text-[11px] font-semibold transition ${
                activeCategory === tab.id
                  ? "bg-sky-500 text-white shadow-sm"
                  : isLight
                  ? "text-slate-600 hover:bg-slate-100 hover:text-slate-900"
                  : "text-slate-300 hover:bg-white/[0.06] hover:text-white"
              }`}
            >
              {tab.label}
            </button>
          ))}
        </div>
        {/* Right fade mask so scrolling tabs look polished */}
        <div
          aria-hidden
          className={`pointer-events-none absolute inset-y-0 right-0 w-8 bg-gradient-to-l to-transparent ${
            isLight
              ? "from-white"
              : isAmoled
              ? "from-black"
              : "from-[#090F1E]"
          }`}
        />
      </div>

      {authNotice && (
        <div className="flex shrink-0 items-center justify-between border-b border-cyan-400/25 bg-cyan-500/10 px-3.5 py-2 text-xs text-cyan-100">
          <span>{authNotice}</span>
          <Link
            href="/login"
            className="ml-2 shrink-0 rounded-full bg-cyan-400 px-3 py-0.5 font-semibold text-slate-950"
          >
            Sign In
          </Link>
        </div>
      )}

      {/* Vertical Full-Screen Snap-Scroll Shorts Deck with Instagram-style On-Demand Fetching */}
      {switchingCategory ? (
        <div className="flex flex-1 flex-col items-center justify-center gap-2.5 px-6 text-center">
          <Loader2
            className={`h-6 w-6 animate-spin ${
              isLight ? "text-blue-600" : "text-cyan-400"
            }`}
          />
          <p
            className={`text-xs font-medium ${
              isLight ? "text-slate-600" : "text-slate-400"
            }`}
          >
            Loading stories...
          </p>
        </div>
      ) : drops.length === 0 ? (
        <div className="flex flex-1 flex-col items-center justify-center px-6 text-center">
          <p
            className={`text-sm font-semibold ${
              isLight ? "text-slate-800" : "text-slate-200"
            }`}
          >
            No published stories in this category yet.
          </p>
          <p
            className={`mt-1 text-xs ${
              isLight ? "text-slate-500" : "text-slate-400"
            }`}
          >
            Switch back to My Feed or check back soon for new drops.
          </p>
          {activeCategory !== "all" && (
            <button
              type="button"
              onClick={() => void handleSelectCategory("all")}
              className={`mt-4 rounded-full px-4 py-1.5 text-xs font-bold ${
                isLight
                  ? "bg-blue-600 text-white"
                  : "bg-cyan-400 text-slate-950"
              }`}
            >
              Back to My Feed
            </button>
          )}
        </div>
      ) : (
        <div
          ref={deckRef}
          onScroll={handleDeckScroll}
          className="flex-1 snap-y snap-mandatory overflow-y-scroll scroll-smooth"
        >
          {drops.map((drop, index) => (
            <ShortsNewsCard
              key={drop.id}
              drop={drop}
              showSwipeHint={index === 0 && (drops.length > 1 || hasMore)}
              onToggleReaction={handleToggleReaction}
              onListenStory={(id) => openAudioBriefing("single", id, true)}
              onOpenTranscript={(id) => openAudioBriefing("single", id, false)}
            />
          ))}

          {/* On-demand infinite scroll loader / snap-aligned end-of-feed card */}
          {loadingMore ? (
            <div className="flex h-28 snap-start items-center justify-center gap-2 py-6">
              <Loader2
                className={`h-4 w-4 animate-spin ${
                  isLight ? "text-blue-600" : "text-cyan-400"
                }`}
              />
              <span
                className={`text-xs font-medium ${
                  isLight ? "text-slate-500" : "text-slate-400"
                }`}
              >
                Loading more drops...
              </span>
            </div>
          ) : !hasMore ? (
            <div className="flex h-full snap-start snap-always items-center justify-center p-4">
              <div
                className={`flex w-full max-w-[360px] flex-col items-center rounded-3xl border px-6 py-10 text-center ${
                  isLight
                    ? "border-slate-200 bg-white shadow-[0_10px_30px_rgba(15,23,42,0.08)]"
                    : isAmoled
                    ? "border-white/10 bg-[#090C14]"
                    : "border-white/[0.08] bg-[#111B30]"
                }`}
              >
                <div
                  className={`flex h-12 w-12 items-center justify-center rounded-full ${
                    isLight
                      ? "bg-emerald-50 text-emerald-600"
                      : "bg-emerald-500/15 text-emerald-400"
                  }`}
                >
                  <CheckCircle2 className="h-6 w-6" />
                </div>

                <h3
                  className={`mt-4 text-lg font-bold tracking-tight ${
                    isLight ? "text-slate-900" : "text-white"
                  }`}
                >
                  No more stories for you today
                </h3>

                <p
                  className={`mt-1.5 text-xs leading-relaxed ${
                    isLight ? "text-slate-500" : "text-slate-400"
                  }`}
                >
                  You&apos;ve reached the end of today&apos;s drops. Want to jump back to the top?
                </p>

                <button
                  type="button"
                  onClick={() =>
                    deckRef.current?.scrollTo({ top: 0, behavior: "smooth" })
                  }
                  className={`mt-6 inline-flex w-full items-center justify-center gap-2 rounded-full px-5 py-3 text-xs font-extrabold tracking-wide transition hover:brightness-110 active:scale-[0.99] ${
                    isLight
                      ? "bg-blue-600 text-white shadow-sm"
                      : "cta-gradient text-slate-950 shadow-glow"
                  }`}
                >
                  <ArrowUp className="h-4 w-4 stroke-[2.6]" />
                  Go to Top
                </button>

                <button
                  type="button"
                  disabled={refreshing}
                  onClick={() => void handleRefreshLatest()}
                  className={`mt-2.5 inline-flex items-center gap-1.5 rounded-full px-4 py-1.5 text-[11px] font-semibold transition ${
                    isLight
                      ? "text-slate-500 hover:bg-slate-100 hover:text-slate-800"
                      : "text-slate-400 hover:bg-white/[0.06] hover:text-slate-200"
                  }`}
                >
                  <RefreshCw
                    className={`h-3 w-3 ${refreshing ? "animate-spin" : ""}`}
                  />
                  Check for new drops
                </button>
              </div>
            </div>
          ) : null}
        </div>
      )}

      {/* Top 5 / Full Feed / Single Story Audio Briefing + Live Synchronized Transcript */}
      <AudioBriefingPlayer
        drops={drops}
        open={audioOpen}
        mode={audioMode}
        singleDropId={singleDropId}
        autoPlaySignal={autoPlaySignal}
        onModeChange={(nextMode) => setAudioMode(nextMode)}
        onClose={() => setAudioOpen(false)}
        onJumpToDrop={(dropId) => {
          void handleSelectCategory("all");
          scrollToDrop(dropId);
        }}
      />
    </div>
  );
}
