"use client";

import { useCallback, useEffect, useRef, useState } from "react";
import Link from "next/link";
import { useRouter } from "next/navigation";
import { useSession } from "next-auth/react";
import {
  ArrowRight,
  ArrowUp,
  CheckCircle2,
  Headphones,
  Lock,
  RefreshCw,
  Settings,
} from "lucide-react";

import { AudioBriefingPlayer } from "@/components/pwa/audio-briefing-player";
import { DropLoader } from "@/components/pwa/drop-loader";
import { ShortsNewsCard } from "@/components/pwa/shorts-news-card";
import { SignInPromptDialog } from "@/components/pwa/sign-in-prompt-dialog";
import { usePreferences } from "@/components/settings/preferences-provider";
import type { AudioBriefingMode } from "@/lib/audio-briefing";
import { compareByDayAndPriority } from "@/lib/priority";
import { createBrowserSupabaseClient } from "@/lib/supabase/client";
import type { DropWithMeta, ReactionEmoji } from "@/types/database";

interface FeedClientProps {
  initialDrops: DropWithMeta[];
  initialHasMore: boolean;
  isAuthenticated?: boolean;
  demoMode: boolean;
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

function rankDropsForSession(
  items: DropWithMeta[],
  seenSet: Set<string>,
  rotateIfAllSeen: boolean
): DropWithMeta[] {
  const sortedByDailyPriority = [...items].sort(compareByDayAndPriority);
  const unseen = sortedByDailyPriority.filter((item) => !seenSet.has(item.id));
  const seen = sortedByDailyPriority.filter((item) => seenSet.has(item.id));

  if (unseen.length > 0) {
    return [...unseen, ...seen];
  }

  if (rotateIfAllSeen && seen.length > 2) {
    // Keep P1 Lead stories pinned at the very top while rotating lower-priority stories
    const pinnedLead = seen.filter((item) => (item.ai_priority_score ?? 0) >= 95);
    const rotatable = seen.filter((item) => (item.ai_priority_score ?? 0) < 95);
    if (rotatable.length <= 2) return sortedByDailyPriority;
    const recentPoolSize = Math.min(8, rotatable.length);
    const recentPool = rotatable.slice(0, recentPoolSize);
    const rest = rotatable.slice(recentPoolSize);
    const shift = 1 + Math.floor(Math.random() * (recentPool.length - 1));
    const rotated = [...recentPool.slice(shift), ...recentPool.slice(0, shift)];
    return [...pinnedLead, ...rotated, ...rest];
  }

  return sortedByDailyPriority;
}

export function FeedClient({
  initialDrops,
  initialHasMore,
  isAuthenticated = false,
  demoMode,
}: FeedClientProps) {
  const router = useRouter();
  const { data: session, status: sessionStatus } = useSession();
  const isSignedIn =
    sessionStatus === "authenticated" ||
    (sessionStatus === "loading" && isAuthenticated);
  const { preferences } = usePreferences();
  const isLight = preferences.theme === "light";
  const isAmoled = preferences.theme === "amoled";

  const [drops, setDrops] = useState<DropWithMeta[]>(initialDrops);
  const [hasMore, setHasMore] = useState(initialHasMore);
  const [loadingMore, setLoadingMore] = useState(false);
  const [refreshing, setRefreshing] = useState(false);

  // Audio Briefing + Live Lyrics state
  const [audioOpen, setAudioOpen] = useState(false);
  const [audioMode, setAudioMode] = useState<AudioBriefingMode>("top5");
  const [singleDropId, setSingleDropId] = useState<string | undefined>(undefined);
  const [autoPlaySignal, setAutoPlaySignal] = useState(0);
  const [signInPromptOpen, setSignInPromptOpen] = useState(false);

  const deckRef = useRef<HTMLDivElement | null>(null);
  const nextOffsetRef = useRef<number>(initialDrops.length);
  const loadingMoreRef = useRef<boolean>(false);
  const seenIdsRef = useRef<string[]>([]);

  // Apply unseen-first newest ranking on client mount so every open surfaces fresh news
  useEffect(() => {
    const storedSeen = readSeenIds();
    seenIdsRef.current = storedSeen;
    const seenSet = new Set(storedSeen);
    setDrops((prev) => rankDropsForSession(prev, seenSet, true));
  }, []);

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

  const fetchLatest = useCallback(async (scrollTop = false, rotate = false) => {
    const response = await fetch(`/api/drops?limit=20&offset=0`, {
      cache: "no-store",
    });
    if (!response.ok) return;
    const data = (await response.json()) as DropsPageResponse;
    const seenSet = new Set(seenIdsRef.current);
    setDrops(rankDropsForSession(data.drops, seenSet, rotate));
    setHasMore(data.hasMore);
    nextOffsetRef.current = data.nextOffset;
    if (scrollTop) {
      deckRef.current?.scrollTo({ top: 0, behavior: "smooth" });
    }
  }, []);

  const loadMoreDrops = useCallback(async () => {
    if (!isSignedIn || loadingMoreRef.current || !hasMore) return;
    loadingMoreRef.current = true;
    setLoadingMore(true);
    try {
      const response = await fetch(
        `/api/drops?limit=${PAGE_SIZE}&offset=${nextOffsetRef.current}`,
        { cache: "no-store" }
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
      nextOffsetRef.current = data.nextOffset;
    } finally {
      loadingMoreRef.current = false;
      setLoadingMore(false);
    }
  }, [hasMore, isSignedIn]);

  const handleDeckScroll = useCallback(() => {
    const el = deckRef.current;
    if (!el || !hasMore || loadingMoreRef.current) return;
    const cardHeight = el.clientHeight || 600;
    const remainingPx = el.scrollHeight - el.scrollTop - cardHeight;
    if (remainingPx <= cardHeight * 1.6) {
      void loadMoreDrops();
    }
  }, [hasMore, loadMoreDrops]);

  // Realtime sync for new drops and reactions
  useEffect(() => {
    if (demoMode) return;
    const supabase = createBrowserSupabaseClient();
    if (!supabase) return;

    const refreshWindow = async () => {
      const count = Math.min(30, Math.max(20, nextOffsetRef.current));
      const response = await fetch(`/api/drops?limit=${count}&offset=0`, {
        cache: "no-store",
      });
      if (!response.ok) return;
      const data = (await response.json()) as DropsPageResponse;
      setDrops((prev) => {
        const byId = new Map(data.drops.map((d) => [d.id, d]));
        const updatedExisting = prev
          .map((item) => byId.get(item.id))
          .filter((item): item is DropWithMeta => Boolean(item));
        const existingIds = new Set(updatedExisting.map((item) => item.id));
        const brandNew = data.drops
          .filter((item) => !existingIds.has(item.id))
          .sort((a, b) => getDropTimestamp(b) - getDropTimestamp(a));
        return [...brandNew, ...updatedExisting];
      });
      setHasMore(data.hasMore);
      nextOffsetRef.current = data.nextOffset;
    };

    const channel = supabase
      .channel("daily-drop-feed")
      .on(
        "postgres_changes",
        { event: "*", schema: "public", table: "drops" },
        () => void refreshWindow()
      )
      .on(
        "postgres_changes",
        { event: "*", schema: "public", table: "reactions" },
        () => void refreshWindow()
      )
      .subscribe();

    return () => {
      void supabase.removeChannel(channel);
    };
  }, [demoMode]);

  const handleToggleReaction = async (dropId: string, emoji: ReactionEmoji) => {
    if (sessionStatus !== "loading" && !session?.user) {
      router.push("/login?next=/");
      return;
    }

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
    if (refreshing) return;
    setRefreshing(true);
    try {
      await fetchLatest(true, true);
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
        <button
          type="button"
          onClick={() => openAudioBriefing("top5", undefined, true)}
          aria-label="Listen to Top News"
          title="Top News Audio"
          className="pointer-events-auto flex h-9 w-9 items-center justify-center rounded-full bg-gradient-to-tr from-[#6366F1] via-[#38BDF8] to-[#EC4899] text-white shadow-[0_4px_16px_rgba(99,102,241,0.45)] ring-1 ring-white/35 transition hover:brightness-110 active:scale-95"
        >
          <Headphones className="h-[18px] w-[18px] stroke-[2.2]" />
        </button>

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
      {drops.length === 0 ? (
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
    </div>
  );
}
