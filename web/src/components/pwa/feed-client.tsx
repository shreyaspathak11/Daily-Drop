"use client";

import { useCallback, useEffect, useRef, useState } from "react";
import Link from "next/link";
import { useRouter } from "next/navigation";
import { useSession } from "next-auth/react";
import {
  ArrowRight,
  ArrowUp,
  CheckCircle2,
  Gamepad2,
  Headphones,
  Lock,
  RefreshCw,
  Settings,
} from "lucide-react";

import { useAppData } from "@/components/pwa/app-data-provider";
import { AudioBriefingPlayer } from "@/components/pwa/audio-briefing-player";
import { CatchTheDropModal } from "@/components/pwa/catch-the-drop-modal";
import { CommentsSheet } from "@/components/pwa/comments-sheet";
import { NavigationGuideModal } from "@/components/pwa/navigation-guide-modal";
import { PostSkeletonCard } from "@/components/pwa/post-skeleton-card";
import { ShortsNewsCard } from "@/components/pwa/shorts-news-card";
import { SignInPromptDialog } from "@/components/pwa/sign-in-prompt-dialog";
import { usePreferences } from "@/components/settings/preferences-provider";
import { useDailyGameQuery } from "@/hooks/use-daily-queries";
import type { AudioBriefingMode } from "@/lib/audio-briefing";
import { compareByDayAndPriority } from "@/lib/priority";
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
    pendingNewDrops,
    applyPendingNewDrops,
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
    checkForNewDrops,
  } = useAppData();

  const [refreshing, setRefreshing] = useState(false);

  // Audio Briefing + Live Lyrics state
  const [audioOpen, setAudioOpen] = useState(false);
  const [audioMode, setAudioMode] = useState<AudioBriefingMode>("top5");
  const [singleDropId, setSingleDropId] = useState<string | undefined>(undefined);
  const [autoPlaySignal, setAutoPlaySignal] = useState(0);
  const [signInPromptOpen, setSignInPromptOpen] = useState(false);
  const [guideOpen, setGuideOpen] = useState(false);
  const [gameOpen, setGameOpen] = useState(false);
  const [commentsDropId, setCommentsDropId] = useState<string | null>(null);
  const { data: dailyGame } = useDailyGameQuery(true);
  const gameStreak = dailyGame?.stats?.streak ?? 0;

  const deckRef = useRef<HTMLDivElement | null>(null);
  const nextOffsetRef = useRef<number>(nextOffset);
  const loadingMoreRef = useRef<boolean>(false);
  const restoredScrollRef = useRef<boolean>(false);
  const scrollRafRef = useRef<number | null>(null);
  const handledTargetDropRef = useRef<string | null>(null);

  useEffect(() => {
    nextOffsetRef.current = nextOffset;
  }, [nextOffset]);

  // Clear any stuck pagination lock after returning from long background suspension
  useEffect(() => {
    loadingMoreRef.current = false;
  }, [resumeVersion]);

  useEffect(() => {
    return () => {
      if (scrollRafRef.current !== null) {
        window.cancelAnimationFrame(scrollRafRef.current);
      }
    };
  }, []);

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

  // Load deterministic feed queue once (never shuffles or jumps on tab switch)
  useEffect(() => {
    void ensureFeedLoaded({
      limit: isSignedIn ? 12 : FREE_GUEST_LIMIT,
    });
  }, [ensureFeedLoaded, isSignedIn]);

  // Jump directly to a specific story when navigated from Activity or a shared link (/?drop=<id>)
  useEffect(() => {
    if (typeof window === "undefined") return;
    const params = new URLSearchParams(window.location.search);
    const targetDropId = params.get("drop")?.trim();
    if (!targetDropId || handledTargetDropRef.current === targetDropId) return;
    if (!feedLoaded && drops.length === 0) return;

    handledTargetDropRef.current = targetDropId;
    restoredScrollRef.current = true;

    const focusDrop = (id: string) => {
      requestAnimationFrame(() => {
        const el = deckRef.current?.querySelector(`[data-drop-id="${id}"]`);
        if (el) {
          el.scrollIntoView({ behavior: "auto", block: "start" });
          if (deckRef.current) {
            setFeedScrollTop(deckRef.current.scrollTop);
          }
        }
      });
      window.history.replaceState(null, "", "/");
    };

    const alreadyLoaded = drops.some((d) => d.id === targetDropId);
    if (alreadyLoaded) {
      focusDrop(targetDropId);
      return;
    }

    // Fetch the target drop if it's older than the currently loaded page
    void (async () => {
      try {
        const response = await fetch(`/api/drops/${encodeURIComponent(targetDropId)}`, {
          cache: "no-store",
        });
        if (!response.ok) return;
        const payload = (await response.json()) as { drop?: DropWithMeta };
        if (payload.drop) {
          const target = payload.drop;
          setDrops((prev) =>
            prev.some((d) => d.id === target.id) ? prev : [target, ...prev]
          );
          setTimeout(() => focusDrop(target.id), 40);
        }
      } catch {
        // Ignore transient fetch errors
      }
    })();
  }, [drops, feedLoaded, setDrops, setFeedScrollTop]);

  // Restore exact vertical card position ONCE on mount when returning from another tab
  useEffect(() => {
    if (restoredScrollRef.current) return;
    if (
      typeof window !== "undefined" &&
      new URLSearchParams(window.location.search).has("drop")
    ) {
      return;
    }
    const el = deckRef.current;
    if (el && drops.length > 0) {
      restoredScrollRef.current = true;
      if (feedScrollTop > 0 && el.scrollTop === 0) {
        el.scrollTop = feedScrollTop;
      }
    }
  }, [drops.length, feedScrollTop]);

  const loadMoreDrops = useCallback(async () => {
    if (!isSignedIn || loadingMoreRef.current || !hasMore) return;
    loadingMoreRef.current = true;
    const controller = new AbortController();
    const timer = setTimeout(() => controller.abort(), 10_000);
    try {
      const response = await fetch(
        `/api/drops?limit=${PAGE_SIZE}&offset=${nextOffsetRef.current}`,
        { cache: "no-store", signal: controller.signal }
      );
      if (!response.ok) return;
      const data = (await response.json()) as DropsPageResponse;

      // Append strictly newer-offset older items to the tail — never reorder existing items!
      setDrops((prev) => {
        const existing = new Set(prev.map((item) => item.id));
        const uniqueNext = data.drops
          .filter((item) => !existing.has(item.id))
          .sort(compareByDayAndPriority);
        if (uniqueNext.length === 0) return prev;
        return [...prev, ...uniqueNext];
      });
      setHasMore(data.hasMore);
      setNextOffset(data.nextOffset);
    } catch {
      // Ignore abort/timeout on background switch
    } finally {
      clearTimeout(timer);
      loadingMoreRef.current = false;
    }
  }, [hasMore, isSignedIn, setDrops, setHasMore, setNextOffset]);

  const handleDeckScroll = useCallback(() => {
    if (scrollRafRef.current !== null) return;
    scrollRafRef.current = window.requestAnimationFrame(() => {
      scrollRafRef.current = null;
      const el = deckRef.current;
      if (!el) return;
      setFeedScrollTop(el.scrollTop);
      if (!hasMore || loadingMoreRef.current) return;
      const cardHeight = el.clientHeight || 600;
      const remainingPx = el.scrollHeight - el.scrollTop - cardHeight;
      if (remainingPx <= cardHeight * 2.5) {
        void loadMoreDrops();
      }
    });
  }, [hasMore, loadMoreDrops, setFeedScrollTop]);

  // Non-disruptive Realtime sync: stage new drops into the floating "New Drops" pill
  // without ever replacing or shifting the user's current reading position.
  useEffect(() => {
    if (demoMode) return;
    const supabase = createBrowserSupabaseClient();
    if (!supabase) return;

    const channel = supabase
      .channel(`daily-drop-feed-${resumeVersion}`)
      .on(
        "postgres_changes",
        { event: "INSERT", schema: "public", table: "drops" },
        () => void checkForNewDrops(isSignedIn ? 12 : FREE_GUEST_LIMIT)
      )
      .subscribe();

    return () => {
      void supabase.removeChannel(channel);
    };
  }, [checkForNewDrops, demoMode, isSignedIn, resumeVersion]);

  const handleToggleReaction = useCallback(
    async (dropId: string, emoji: ReactionEmoji) => {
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
    },
    [router, session?.user, sessionStatus, setDrops]
  );

  const handleRefreshLatest = async () => {
    if (refreshing) return;
    setRefreshing(true);
    try {
      await ensureFeedLoaded({ force: true, limit: 20 });
      setFeedScrollTop(0);
      deckRef.current?.scrollTo({ top: 0, behavior: "smooth" });
    } finally {
      setRefreshing(false);
    }
  };

  const handleApplyPendingNewDrops = () => {
    applyPendingNewDrops();
    setFeedScrollTop(0);
    requestAnimationFrame(() => {
      deckRef.current?.scrollTo({ top: 0, behavior: "smooth" });
    });
  };

  const openAudioBriefing = useCallback(
    (mode: AudioBriefingMode, targetDropId?: string, autoPlay = true) => {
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
    },
    [isSignedIn]
  );

  const handleListenStory = useCallback(
    (id: string) => openAudioBriefing("single", id, true),
    [openAudioBriefing]
  );

  const handleOpenComments = useCallback((drop: DropWithMeta) => {
    setCommentsDropId(drop.id);
  }, []);

  const handleCommentAdded = useCallback(
    (dropId: string) => {
      setDrops((prev) =>
        prev.map((d) =>
          d.id === dropId ? { ...d, comment_count: d.comment_count + 1 } : d
        )
      );
    },
    [setDrops]
  );

  const activeCommentsDrop = commentsDropId
    ? drops.find((d) => d.id === commentsDropId) ?? null
    : null;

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
            <Gamepad2 className="h-[19px] w-[19px] stroke-[2.3]" />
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

      {/* Non-disruptive floating pill when newer stories arrive while reading */}
      {pendingNewDrops.length > 0 && drops.length > 0 && (
        <div
          className="pointer-events-none absolute inset-x-0 z-30 flex justify-center"
          style={{
            top: "calc(max(0.5rem, env(safe-area-inset-top, 0px)) + 3.4rem)",
          }}
        >
          <button
            type="button"
            onClick={handleApplyPendingNewDrops}
            className={`pointer-events-auto inline-flex items-center gap-1.5 rounded-full border px-3.5 py-1.5 text-xs font-bold backdrop-blur-md transition active:scale-95 ${
              isLight
                ? "border-indigo-200 bg-white/95 text-indigo-700 shadow-[0_8px_24px_rgba(79,70,229,0.2)] hover:bg-white"
                : isAmoled
                ? "border-cyan-400/45 bg-black/95 text-cyan-200 shadow-[0_8px_24px_rgba(14,165,233,0.35)] hover:bg-zinc-950"
                : "border-sky-300/45 bg-slate-950/90 text-sky-200 shadow-[0_8px_24px_rgba(14,165,233,0.35)] hover:bg-slate-900"
            }`}
          >
            <ArrowUp
              className={`h-3.5 w-3.5 stroke-[2.6] ${
                isLight ? "text-indigo-600" : "text-cyan-300"
              }`}
            />
            <span>
              {pendingNewDrops.length} New{" "}
              {pendingNewDrops.length === 1 ? "Drop" : "Drops"}
            </span>
          </button>
        </div>
      )}

      {/* Full-bleed snap-scroll Shorts deck */}
      {drops.length === 0 && (feedLoading || !feedLoaded) ? (
        <div className="flex-1 overflow-hidden">
          <PostSkeletonCard />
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
          className="flex-1 snap-y snap-mandatory overflow-y-scroll overscroll-y-contain touch-pan-y no-scrollbar"
        >
          {visibleDrops.map((drop) => (
            <ShortsNewsCard
              key={drop.id}
              drop={drop}
              onToggleReaction={handleToggleReaction}
              onListenStory={handleListenStory}
              onOpenComments={handleOpenComments}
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
          ) : hasMore ? (
            <PostSkeletonCard />
          ) : (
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
          )}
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

      <CommentsSheet
        drop={activeCommentsDrop}
        onClose={() => setCommentsDropId(null)}
        onCommentAdded={handleCommentAdded}
      />
    </div>
  );
}
