"use client";

import {
  createContext,
  useCallback,
  useContext,
  useEffect,
  useRef,
  useState,
  type Dispatch,
  type SetStateAction,
} from "react";
import { useQueryClient } from "@tanstack/react-query";

import { compareByDayAndPriority } from "@/lib/priority";
import { fetchJsonWithAbort, queryKeys } from "@/lib/query-keys";
import type { DropWithMeta } from "@/types/database";

const FEED_CACHE_KEY = "dd_feed_cache_v1";
const SEEN_DROPS_KEY = "dd_seen_drop_ids";
const FEED_STALE_MS = 2 * 60 * 1000;
const RESUME_REFRESH_MS = 2 * 60 * 1000;

interface DropsPagePayload {
  drops: DropWithMeta[];
  hasMore: boolean;
  nextOffset: number;
}

interface AppDataContextValue {
  drops: DropWithMeta[];
  setDrops: Dispatch<SetStateAction<DropWithMeta[]>>;
  hasMore: boolean;
  setHasMore: Dispatch<SetStateAction<boolean>>;
  nextOffset: number;
  setNextOffset: Dispatch<SetStateAction<number>>;
  feedLoaded: boolean;
  feedLoading: boolean;
  feedScrollTop: number;
  setFeedScrollTop: (top: number) => void;
  resumeVersion: number;
  ensureFeedLoaded: (options?: {
    force?: boolean;
    rotateIfAllSeen?: boolean;
    limit?: number;
  }) => Promise<void>;
}

const AppDataContext = createContext<AppDataContextValue | null>(null);

function readSeenIds(): Set<string> {
  if (typeof window === "undefined") return new Set();
  try {
    const raw = window.localStorage.getItem(SEEN_DROPS_KEY);
    if (!raw) return new Set();
    const parsed = JSON.parse(raw);
    return Array.isArray(parsed)
      ? new Set(parsed.filter((v): v is string => typeof v === "string"))
      : new Set();
  } catch {
    return new Set();
  }
}

export function rankDropsForSession(
  items: DropWithMeta[],
  seenSet: Set<string>,
  rotateIfAllSeen: boolean
): DropWithMeta[] {
  if (items.length <= 1) return items;
  const sortedByDailyPriority = [...items].sort(compareByDayAndPriority);
  const unseen = sortedByDailyPriority.filter((item) => !seenSet.has(item.id));
  const seen = sortedByDailyPriority.filter((item) => seenSet.has(item.id));

  if (unseen.length > 0) {
    return [...unseen, ...seen];
  }

  if (rotateIfAllSeen && seen.length > 2) {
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

export function AppDataProvider({ children }: { children: React.ReactNode }) {
  const queryClient = useQueryClient();

  const [drops, setDrops] = useState<DropWithMeta[]>([]);
  const [hasMore, setHasMore] = useState(true);
  const [nextOffset, setNextOffset] = useState(0);
  const [feedLoaded, setFeedLoaded] = useState(false);
  const [feedLoading, setFeedLoading] = useState(false);
  const [resumeVersion, setResumeVersion] = useState(0);

  const feedFetchedAtRef = useRef<number>(0);
  const feedScrollTopRef = useRef<number>(0);
  const hiddenAtRef = useRef<number | null>(null);
  const dropsCountRef = useRef<number>(0);

  useEffect(() => {
    dropsCountRef.current = drops.length;
    if (drops.length > 0 && typeof window !== "undefined") {
      try {
        window.sessionStorage.setItem(
          FEED_CACHE_KEY,
          JSON.stringify({
            drops: drops.slice(0, 12),
            hasMore,
            nextOffset,
            savedAt: Date.now(),
          })
        );
      } catch {
        // Ignore storage quota errors
      }
    }
  }, [drops, hasMore, nextOffset]);

  // Instant warm restore from sessionStorage if the browser reloaded a discarded tab
  useEffect(() => {
    try {
      const raw = window.sessionStorage.getItem(FEED_CACHE_KEY);
      if (!raw) return;
      const parsed = JSON.parse(raw) as {
        drops?: DropWithMeta[];
        hasMore?: boolean;
        nextOffset?: number;
        savedAt?: number;
      };
      if (Array.isArray(parsed.drops) && parsed.drops.length > 0) {
        setDrops(parsed.drops);
        setHasMore(Boolean(parsed.hasMore));
        setNextOffset(parsed.nextOffset ?? parsed.drops.length);
        setFeedLoaded(true);
        feedFetchedAtRef.current = parsed.savedAt ?? 0;
      }
    } catch {
      // Ignore corrupt cache
    }
  }, []);

  const ensureFeedLoaded = useCallback(
    async (options?: {
      force?: boolean;
      rotateIfAllSeen?: boolean;
      limit?: number;
    }) => {
      const force = options?.force ?? false;
      const isFresh =
        dropsCountRef.current > 0 &&
        Date.now() - feedFetchedAtRef.current < FEED_STALE_MS;

      if (!force && isFresh) return;

      if (dropsCountRef.current === 0) {
        setFeedLoading(true);
      }

      try {
        const limit = options?.limit ?? 12;
        const data = await queryClient.fetchQuery<DropsPagePayload>({
          queryKey: queryKeys.feed(limit),
          queryFn: ({ signal }) =>
            fetchJsonWithAbort<DropsPagePayload>(
              `/api/drops?limit=${limit}&offset=0`,
              signal
            ),
          staleTime: force ? 0 : FEED_STALE_MS,
        });
        if (!data) return;

        const seenSet = readSeenIds();
        const ranked = rankDropsForSession(
          data.drops,
          seenSet,
          options?.rotateIfAllSeen ?? dropsCountRef.current === 0
        );

        setDrops((prev) => {
          if (force || prev.length === 0) {
            return ranked;
          }
          const byId = new Map(data.drops.map((d) => [d.id, d]));
          const updatedExisting = prev.map((item) => byId.get(item.id) ?? item);
          const existingIds = new Set(updatedExisting.map((item) => item.id));
          const brandNew = ranked.filter((item) => !existingIds.has(item.id));
          return [...brandNew, ...updatedExisting];
        });
        setHasMore(data.hasMore);
        setNextOffset((prev) =>
          force || prev === 0 ? data.nextOffset : Math.max(prev, data.nextOffset)
        );
        setFeedLoaded(true);
        feedFetchedAtRef.current = Date.now();
      } catch {
        // Keep cached feed intact on transient network failure
      } finally {
        setFeedLoading(false);
      }
    },
    [queryClient]
  );

  // Recover cleanly when user returns to the PWA after backgrounding
  useEffect(() => {
    const handleVisibility = () => {
      if (document.visibilityState === "hidden") {
        hiddenAtRef.current = Date.now();
        return;
      }

      const hiddenAt = hiddenAtRef.current;
      hiddenAtRef.current = null;
      const awayMs = hiddenAt ? Date.now() - hiddenAt : 0;

      setFeedLoading(false);
      setResumeVersion((v) => v + 1);

      if (awayMs >= RESUME_REFRESH_MS) {
        void ensureFeedLoaded({ force: false, rotateIfAllSeen: false });
      }
    };

    const handlePageShow = (event: PageTransitionEvent) => {
      if (event.persisted) {
        setFeedLoading(false);
        setResumeVersion((v) => v + 1);
      }
    };

    document.addEventListener("visibilitychange", handleVisibility);
    window.addEventListener("pageshow", handlePageShow);
    return () => {
      document.removeEventListener("visibilitychange", handleVisibility);
      window.removeEventListener("pageshow", handlePageShow);
    };
  }, [ensureFeedLoaded]);

  const setFeedScrollTop = useCallback((top: number) => {
    feedScrollTopRef.current = top;
  }, []);

  return (
    <AppDataContext.Provider
      value={{
        drops,
        setDrops,
        hasMore,
        setHasMore,
        nextOffset,
        setNextOffset,
        feedLoaded,
        feedLoading,
        feedScrollTop: feedScrollTopRef.current,
        setFeedScrollTop,
        resumeVersion,
        ensureFeedLoaded,
      }}
    >
      {children}
    </AppDataContext.Provider>
  );
}

export function useAppData(): AppDataContextValue {
  const ctx = useContext(AppDataContext);
  if (!ctx) {
    throw new Error("useAppData must be used inside AppDataProvider");
  }
  return ctx;
}
