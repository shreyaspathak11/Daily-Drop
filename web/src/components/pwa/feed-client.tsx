"use client";

import { useCallback, useEffect, useRef, useState } from "react";
import Link from "next/link";
import { useRouter } from "next/navigation";
import { useSession } from "next-auth/react";
import {
  ArrowRight,
  ArrowUp,
  CheckCircle2,
  Droplets,
  Headphones,
  Lock,
  RefreshCw,
  Settings,
} from "lucide-react";

import { useAppData } from "@/components/pwa/app-data-provider";
import { AudioBriefingPlayer } from "@/components/pwa/audio-briefing-player";
import { CatchTheDropModal } from "@/components/pwa/catch-the-drop-modal";
import { DropLoader } from "@/components/pwa/drop-loader";
import { NavigationGuideModal } from "@/components/pwa/navigation-guide-modal";
import { ShortsNewsCard } from "@/components/pwa/shorts-news-card";
import { SignInPromptDialog } from "@/components/pwa/sign-in-prompt-dialog";
import { usePreferences } from "@/components/settings/preferences-provider";
import { useDailyGameQuery } from "@/hooks/use-daily-queries";
import type { AudioBriefingMode } from "@/lib/audio-briefing";
import { applyOptimisticReactionToggle } from "@/lib/reactions";
import { createBrowserSupabaseClient } from "@/lib/supabase/client";
import type { DropWithMeta, ReactionEmoji } from "@/types/database";

interface FeedClientProps {
  demoMode?: boolean;
}

interface DropsPageResponse {
  drops: DropWithMeta[];
  hasMore: boolean;
  nextOffset: number;
}

const PAGE_SIZE = 10;
const FREE_GUEST_LIMIT = 2;
const SEEN_STORAGE_KEY = "dd_seen_drop_ids";
const MAX_SEEN_IDS = 200;

function readSeenIds(): string[] {
  if (typeof window === "undefined") return [];
  try {
    const raw = window.localStorage.getItem(SEEN_STORAGE_KEY);
    if (!raw) return [];
    const parsed = JSON.parse(raw);
    return Array.isArray(parsed) ? parsed.map(String) : [];
  } catch {
    return [];
  }
}

function saveSeenIds(ids: string[]): void {
  if (typeof window === "undefined") return;
  try {
    window.localStorage.setItem(
      SEEN_STORAGE_KEY,
      JSON.stringify(ids.slice(-MAX_SEEN_IDS))
    );
  } catch {
    // Ignore storage quota errors
  }
}

function getDropTimestamp(drop: DropWithMeta): number {
  const raw = drop.published_at ?? drop.created_at;
  const parsed = Date.parse(raw);
  return Number.isNaN(parsed) ? 0 : parsed;
}

export function FeedClient({ demoMode = false }: FeedClientProps) {
  const router = useRouter();
  const { data: session, status: sessionStatus } = useSession();
  const isSignedIn = sessionStatus === "authenticated";
  const { preferences } = usePreferences();
  const isLight = preferences.theme === "light";
  const isAmoled = preferences.theme === "amoled";

  const {
    drops,
    setDrops,
    hasMore,
    setHasMore,
    nextOffset,
    setNextOffset,
    feedLoaded,
    feedLoading,
    feedScrollTop,
    setFeedScrollTop,
    resumeVersion,
    ensureFeedLoaded,
  } = useAppData();

  const [loadingMore, setLoadingMore] = useState(false);
  const [refreshing, setRefreshing] = useState(false);

  // Audio Briefing + Live Lyrics state
  const [audioOpen, setAudioOpen] = useState(false);
  const [audioMode, setAudioMode] = useState<AudioBriefingMode>("top5");
  const [singleDropId, setSingleDropId] = useState<string | undefined>(undefined);
  const [autoPlaySignal, setAutoPlaySignal] = useState(0);
  const [signInPromptOpen, setSignInPromptOpen] = useState(false);
  const [guideOpen, setGuideOpen] = useState(false);
  const [gameOpen, setGameOpen] = useState(false);
  const { data: dailyGame } = useDailyGameQuery(true);
  const gameStreak = dailyGame?.stats?.streak ?? 0;

  const deckRef = useRef<HTMLDivElement | null>(null);
  const nextOffsetRef = useRef<number>(nextOffset);
  const loadingMoreRef = useRef<boolean>(false);
  const seenIdsRef = useRef<string[]>([]);

  useEffect(() => {
    nextOffsetRef.current = nextOffset;
  }, [nextOffset]);

  // Show the quick navigation guide ONLY the first time after the user signs in
  useEffect(() => {
    const email = session?.user?.email?.toLowerCase();
    if (sessionStatus !== "authenticated" || !email) return;
    try {
      const seenKey = `dd_nav_guide_seen_v1_${email}`;
      if (window.localStorage.getItem(seenKey) !== "1") {
        setGuideOpen(true);
      }
    } catch {
      // Ignore storage errors
    }
  }, [session?.user?.email, sessionStatus]);

  const closeGuide = () => {
    setGuideOpen(false);
    const email = session?.user?.email?.toLowerCase();
    try {
      if (email) {
        window.localStorage.setItem(`dd_nav_guide_seen_v1_${email}`, "1");
      }
      window.localStorage.setItem("dd_nav_guide_seen_v1", "1");
    } catch {
      // Ignore storage errors
    }
  };

  // Load feed into persistent AppDataProvider once (or silently refresh if stale — never blanks on tab switch)
  useEffect(() => {
    seenIdsRef.current = readSeenIds();
    void ensureFeedLoaded({
      limit: isSignedIn ? 12 : FREE_GUEST_LIMIT,
    });
  }, [ensureFeedLoaded, isSignedIn]);

  // Restore exact vertical card position when returning from Saved, Activity, or Drop detail
  useEffect(() => {
    const el = deckRef.current;
    if (el && drops.length > 0 && feedScrollTop > 0 && el.scrollTop === 0) {
      el.scrollTop = feedScrollTop;
    }
  }, [drops.length, feedScrollTop]);

  // Mark stories as seen as the user reads/swipes past them
  useEffect(() => {
    const deck = deckRef.current;
    if (!deck || drops.length === 0) return;

    const observer = new IntersectionObserver(
      (entries) => {
        let changed = false;
        const currentSeen = new Set(seenIdsRef.current);
        for (const entry of entries) {
          if (!entry.isIntersecting || entry.intersectionRatio < 0.6) continue;
          const id = entry.target.getAttribute("data-drop-id");
          if (id && !currentSeen.has(id)) {
            currentSeen.add(id);
            changed = true;
          }
        }
        if (changed) {
          const updated = Array.from(currentSeen).slice(-MAX_SEEN_IDS);
          seenIdsRef.current = updated;
          saveSeenIds(updated);
        }
      },
      { root: deck, threshold: [0.6] }
    );

    const cards = deck.querySelectorAll("[data-drop-id]");
    cards.forEach((node) => observer.observe(node));

    return () => observer.disconnect();
  }, [drops]);

  const loadMoreDrops = useCallback(async () => {
    if (!isSignedIn || loadingMoreRef.current || !hasMore) return;
    loadingMoreRef.current = true;
    setLoadingMore(true);
    const controller = new AbortController();
    const timer = setTimeout(() => controller.abort(), 10_000);
    try {
      const response = await fetch(
        `/api/drops?limit=${PAGE_SIZE}&offset=${nextOffsetRef.current}`,
        { cache: "no-store", signal: controller.signal }
      );
      if (!response.ok) return;
      const data = (await response.json()) as DropsPageResponse;

      setDrops((prev) => {
        const existing = new Set(prev.map((item) => item.id));
        const uniqueNext = data.drops
          .filter((item) => !existing.has(item.id))
          .sort((a, b) => getDropTimestamp(b) - getDropTimestamp(a));
        return [...prev, ...uniqueNext];
      });
      setHasMore(data.hasMore);
      setNextOffset(data.nextOffset);
    } catch {
      // Ignore abort/timeout on background switch
    } finally {
      clearTimeout(timer);
      loadingMoreRef.current = false;
      setLoadingMore(false);
    }
  }, [hasMore, isSignedIn, setDrops, setHasMore, setNextOffset]);

  const handleDeckScroll = useCallback(() => {
    const el = deckRef.current;
    if (!el) return;
    setFeedScrollTop(el.scrollTop);
    if (!hasMore || loadingMoreRef.current) return;
    const cardHeight = el.clientHeight || 600;
    const remainingPx = el.scrollHeight - el.scrollTop - cardHeight;
    if (remainingPx <= cardHeight * 1.6) {
      void loadMoreDrops();
    }
  }, [hasMore, loadMoreDrops, setFeedScrollTop]);

  // Realtime sync for new drops and reactions (cleanly reconnects after background resume)
  useEffect(() => {
    if (demoMode) return;
    const supabase = createBrowserSupabaseClient();
    if (!supabase) return;

    const channel = supabase
      .channel(`daily-drop-feed-${resumeVersion}`)
      .on(
        "postgres_changes",
        { event: "*", schema: "public", table: "drops" },
        () => void ensureFeedLoaded({ force: false })
      )
      .on(
        "postgres_changes",
        { event: "*", schema: "public", table: "reactions" },
        () => void ensureFeedLoaded({ force: true, rotateIfAllSeen: false })
      )
      .subscribe();

    return () => {
      void supabase.removeChannel(channel);
    };
  }, [demoMode, ensureFeedLoaded, resumeVersion]);

  const handleToggleReaction = async (dropId: string, emoji: ReactionEmoji) => {
    if (sessionStatus !== "loading" && !session?.user) {
      router.push("/login?next=/");
      return;
    }

    setDrops((prev) =>
      prev.map((drop) =>
        drop.id === dropId
          ? {
              ...drop,
              reactions: applyOptimisticReactionToggle(drop.reactions, emoji),
            }
          : drop
      )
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
    if (refreshing) return;
    setRefreshing(true);
    try {
      await ensureFeedLoaded({ force: true, rotateIfAllSeen: true, limit: 20 });
      setFeedScrollTop(0);
      deckRef.current?.scrollTo({ top: 0, behavior: "smooth" });
    } finally {
      setRefreshing(false);
    }
  };

  const openAudioBriefing = (
    mode: AudioBriefingMode,
    targetDropId?: string,
    autoPlay = true
  ) => {
    if (!isSignedIn) {
      setSignInPromptOpen(true);
      return;
    }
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

  const visibleDrops = isSignedIn ? drops : drops.slice(0, FREE_GUEST_LIMIT);

  return (
    <div
      className="relative flex flex-col overflow-hidden"
      style={{
        height: "calc(100dvh - 68px - env(safe-area-inset-bottom, 0px))",
      }}
    >
      {/* Safe-area-aware transparent overlay top bar (clears iPhone Dynamic Island / Notch) */}
      <header
        className="pointer-events-none absolute inset-x-0 top-0 z-30 flex min-h-14 items-center justify-between px-4 pb-1"
        style={{
          paddingTop: "max(0.5rem, env(safe-area-inset-top, 0px))",
        }}
      >
        <div className="pointer-events-auto flex items-center gap-1.5">
          <button
            type="button"
            onClick={() => openAudioBriefing("top5", undefined, true)}
            aria-label="Listen to Top News"
            title="Top News Audio"
            className="flex h-9 w-9 items-center justify-center rounded-full bg-gradient-to-tr from-[#6366F1] via-[#38BDF8] to-[#EC4899] text-white shadow-[0_4px_16px_rgba(99,102,241,0.45)] ring-1 ring-white/35 transition hover:brightness-110 active:scale-95"
          >
            <Headphones className="h-[18px] w-[18px] stroke-[2.2]" />
          </button>

          <button
            type="button"
            onClick={() => setGameOpen(true)}
            aria-label="Play Catch the Drop daily game"
            title="Catch the Drop — Daily Game"
            className="relative flex h-9 w-9 items-center justify-center rounded-full bg-gradient-to-tr from-sky-500 via-cyan-400 to-emerald-400 text-slate-950 shadow-[0_4px_16px_rgba(14,165,233,0.45)] ring-1 ring-white/40 transition hover:brightness-110 active:scale-95"
          >
            <Droplets className="h-[18px] w-[18px] stroke-[2.4]" />
            {gameStreak > 0 && (
              <span className="absolute -bottom-1 -right-1.5 rounded-full border border-orange-400/80 bg-slate-950 px-1 py-[1px] text-[8.5px] font-extrabold leading-none text-orange-200 shadow">
                🔥{gameStreak}
              </span>
            )}
          </button>
        </div>

        <button
          type="button"
          onClick={() => void handleRefreshLatest()}
          aria-label="Refresh Daily Drop feed"
          className="pointer-events-auto flex items-center gap-1.5 rounded-full px-3 py-1 text-[17px] font-extrabold tracking-tight text-white drop-shadow-[0_1px_8px_rgba(0,0,0,0.65)] transition active:scale-95"
        >
          <span>Daily Drop</span>
          {refreshing && (
            <RefreshCw className="h-3.5 w-3.5 animate-spin opacity-90" />
          )}
        </button>

        <Link
          href="/settings"
          prefetch
          aria-label="Settings"
          title="Settings"
          className="pointer-events-auto flex h-9 w-9 items-center justify-center rounded-full border border-white/15 bg-black/30 text-white backdrop-blur-md transition hover:bg-black/50 active:scale-95"
        >
          <Settings className="h-[18px] w-[18px] stroke-[2]" />
        </Link>
      </header>

      {/* Full-bleed snap-scroll Shorts deck */}
      {drops.length === 0 && (feedLoading || !feedLoaded) ? (
        <div
          className={`flex flex-1 flex-col items-center justify-center px-6 text-center ${
            isLight
              ? "bg-white text-slate-900"
              : isAmoled
              ? "bg-black text-slate-100"
              : "bg-[#0B1120] text-slate-100"
          }`}
        >
          <DropLoader
            compact
            label="Brewing today's tech drops..."
            sublabel="Your feed stays cached as you switch tabs"
          />
        </div>
      ) : drops.length === 0 ? (
        <div
          className={`flex flex-1 flex-col items-center justify-center px-6 text-center ${
            isLight
              ? "bg-white text-slate-900"
              : isAmoled
              ? "bg-black text-slate-100"
              : "bg-[#0B1120] text-slate-100"
          }`}
        >
          <p className="text-sm font-semibold">No stories right now.</p>
          <button
            type="button"
            disabled={refreshing}
            onClick={() => void handleRefreshLatest()}
            className="mt-4 inline-flex items-center gap-1.5 rounded-full bg-indigo-600 px-4 py-2 text-xs font-semibold text-white"
          >
            <RefreshCw
              className={`h-3.5 w-3.5 ${refreshing ? "animate-spin" : ""}`}
            />
            Refresh
          </button>
        </div>
      ) : (
        <div
          ref={deckRef}
          onScroll={handleDeckScroll}
          className="flex-1 snap-y snap-mandatory overflow-y-scroll scroll-smooth no-scrollbar"
        >
          {visibleDrops.map((drop) => (
            <ShortsNewsCard
              key={drop.id}
              drop={drop}
              onToggleReaction={handleToggleReaction}
              onListenStory={(id) => openAudioBriefing("single", id, true)}
            />
          ))}

          {!isSignedIn ? (
            <div
              className={`flex h-full w-full snap-start snap-always flex-col items-center justify-center px-8 text-center ${
                isLight
                  ? "bg-[#F8FAFC] text-slate-900 dd-dot-matrix-light"
                  : isAmoled
                  ? "bg-black text-white dd-dot-matrix-dark"
                  : "bg-[#090F1E] text-white dd-dot-matrix-dark"
              }`}
            >
              <div className="flex w-full max-w-[310px] flex-col items-center">
                <div className="relative flex h-16 w-16 items-center justify-center">
                  <span
                    aria-hidden
                    className="absolute inset-0 rounded-full bg-gradient-to-tr from-indigo-500/40 via-sky-400/30 to-violet-500/40 blur-xl"
                  />
                  <img
                    src="/logo.png"
                    alt="Daily Drop"
                    className="relative z-10 h-16 w-16 rounded-full border border-white/25 object-cover shadow-[0_10px_28px_rgba(79,70,229,0.32)]"
                  />
                  <span
                    className={`absolute -bottom-1 -right-1 z-20 flex h-6 w-6 items-center justify-center rounded-full border shadow-sm ${
                      isLight
                        ? "border-white bg-slate-900 text-white"
                        : "border-slate-900 bg-sky-400 text-slate-950"
                    }`}
                  >
                    <Lock className="h-3 w-3 stroke-[2.5]" />
                  </span>
                </div>

                <h3 className="mt-6 text-[22px] font-extrabold tracking-tight">
                  Sign in for more drops
                </h3>
                <p
                  className={`mt-2 text-xs leading-relaxed ${
                    isLight ? "text-slate-500" : "text-slate-400"
                  }`}
                >
                  You&apos;ve read your {FREE_GUEST_LIMIT} free stories. Sign in
                  to unlock today&apos;s full feed.
                </p>

                <Link
                  href="/login?next=/"
                  className="mt-7 inline-flex w-full items-center justify-center gap-2 rounded-full bg-gradient-to-r from-[#6366F1] via-[#4F46E5] to-[#3B82F6] px-5 py-3.5 text-sm font-bold text-white shadow-[0_10px_28px_rgba(79,70,229,0.32)] transition hover:brightness-105 active:scale-[0.98]"
                >
                  <span>Sign in to continue</span>
                  <ArrowRight className="h-4 w-4 stroke-[2.5]" />
                </Link>

                <button
                  type="button"
                  onClick={() =>
                    deckRef.current?.scrollTo({ top: 0, behavior: "smooth" })
                  }
                  className={`mt-3 inline-flex items-center gap-1.5 rounded-full px-4 py-1.5 text-xs font-medium transition ${
                    isLight
                      ? "text-slate-500 hover:bg-slate-200/70 hover:text-slate-900"
                      : "text-slate-400 hover:bg-white/[0.06] hover:text-white"
                  }`}
                >
                  <ArrowUp className="h-3.5 w-3.5" />
                  Back to top
                </button>
              </div>
            </div>
          ) : loadingMore ? (
            <div className="flex h-32 snap-start items-center justify-center py-4">
              <DropLoader compact label="Loading more..." />
            </div>
          ) : !hasMore ? (
            <div
              className={`flex h-full w-full snap-start snap-always flex-col items-center justify-center px-8 text-center ${
                isLight
                  ? "bg-white text-slate-900"
                  : isAmoled
                  ? "bg-black text-slate-100"
                  : "bg-[#0B1120] text-slate-100"
              }`}
            >
              <div className="flex w-full max-w-[300px] flex-col items-center">
                <div
                  className={`flex h-12 w-12 items-center justify-center rounded-full ${
                    isLight
                      ? "bg-emerald-50 text-emerald-600"
                      : "bg-emerald-500/15 text-emerald-400"
                  }`}
                >
                  <CheckCircle2 className="h-6 w-6" />
                </div>

                <h3 className="mt-4 text-lg font-bold tracking-tight">
                  You&apos;re all caught up
                </h3>
                <p
                  className={`mt-1.5 text-xs leading-relaxed ${
                    isLight ? "text-slate-500" : "text-slate-400"
                  }`}
                >
                  Check back soon for fresh drops.
                </p>

                <button
                  type="button"
                  onClick={() =>
                    deckRef.current?.scrollTo({ top: 0, behavior: "smooth" })
                  }
                  className={`mt-6 inline-flex w-full items-center justify-center gap-2 rounded-full px-5 py-3 text-xs font-bold transition active:scale-[0.98] ${
                    isLight
                      ? "bg-indigo-600 text-white hover:bg-indigo-700"
                      : "bg-white text-slate-950 hover:bg-slate-200"
                  }`}
                >
                  <ArrowUp className="h-4 w-4 stroke-[2.4]" />
                  Back to top
                </button>

                <button
                  type="button"
                  disabled={refreshing}
                  onClick={() => void handleRefreshLatest()}
                  className={`mt-2.5 inline-flex items-center gap-1.5 rounded-full px-4 py-1.5 text-xs font-medium transition ${
                    isLight
                      ? "text-slate-500 hover:bg-slate-100 hover:text-slate-800"
                      : "text-slate-400 hover:bg-white/[0.06] hover:text-slate-200"
                  }`}
                >
                  <RefreshCw
                    className={`h-3.5 w-3.5 ${refreshing ? "animate-spin" : ""}`}
                  />
                  Refresh
                </button>
              </div>
            </div>
          ) : null}
        </div>
      )}

      <AudioBriefingPlayer
        drops={drops}
        open={audioOpen}
        mode={audioMode}
        singleDropId={singleDropId}
        autoPlaySignal={autoPlaySignal}
        onClose={() => setAudioOpen(false)}
        onJumpToDrop={(dropId) => scrollToDrop(dropId)}
      />

      <SignInPromptDialog
        open={signInPromptOpen}
        onClose={() => setSignInPromptOpen(false)}
        callbackPath="/"
      />

      <NavigationGuideModal open={guideOpen} onClose={closeGuide} />

      <CatchTheDropModal
        open={gameOpen}
        onClose={() => setGameOpen(false)}
        onJumpToDrop={(dropId) => scrollToDrop(dropId)}
      />
    </div>
  );
}
