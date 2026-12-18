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

const FEED_CACHE_KEY = "dd_feed_cache_v2";
const FEED_STALE_MS = 2 * 60 * 1000;
const RESUME_CHECK_MS = 2 * 60 * 1000;

interface DropsPagePayload {
  drops: DropWithMeta[];
  hasMore: boolean;
  nextOffset: number;
}

interface AppDataContextValue {
  drops: DropWithMeta[];
  setDrops: Dispatch<SetStateAction<DropWithMeta[]>>;
  pendingNewDrops: DropWithMeta[];
  applyPendingNewDrops: () => void;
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
    limit?: number;
  }) => Promise<void>;
  checkForNewDrops: (limit?: number) => Promise<void>;
}

const AppDataContext = createContext<AppDataContextValue | null>(null);

/** Deterministic newest-first queue ordering (latest day + priority + newest timestamp). */
export function sortDropsQueue(items: DropWithMeta[]): DropWithMeta[] {
  if (items.length <= 1) return items;
  return [...items].sort(compareByDayAndPriority);
}

export function AppDataProvider({ children }: { children: React.ReactNode }) {
  const queryClient = useQueryClient();

  const [drops, setDrops] = useState<DropWithMeta[]>([]);
  const [pendingNewDrops, setPendingNewDrops] = useState<DropWithMeta[]>([]);
  const [hasMore, setHasMore] = useState(true);
  const [nextOffset, setNextOffset] = useState(0);
  const [feedLoaded, setFeedLoaded] = useState(false);
  const [feedLoading, setFeedLoading] = useState(false);
  const [resumeVersion, setResumeVersion] = useState(0);

  const feedFetchedAtRef = useRef<number>(0);
  const feedScrollTopRef = useRef<number>(0);
  const hiddenAtRef = useRef<number | null>(null);
  const dropsRef = useRef<DropWithMeta[]>([]);

  useEffect(() => {
    dropsRef.current = drops;
    if (drops.length > 0 && typeof window !== "undefined") {
      try {
        window.sessionStorage.setItem(
          FEED_CACHE_KEY,
          JSON.stringify({
            drops: drops.slice(0, 15),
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

  // Warm restore from sessionStorage if the browser reloaded a discarded tab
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

  /**
   * Loads the initial deterministic queue (or explicitly replaces on user Pull-to-Refresh).
   * Never randomly shuffles or jumps a user who is already scrolled down.
   */
  const ensureFeedLoaded = useCallback(
    async (options?: { force?: boolean; limit?: number }) => {
      const force = options?.force ?? false;
      const currentDrops = dropsRef.current;
      const isFresh =
        currentDrops.length > 0 &&
        Date.now() - feedFetchedAtRef.current < FEED_STALE_MS;

      if (!force && isFresh) return;

      // If user is already reading further down and this is NOT an explicit refresh,
      // check for newer drops passively without disturbing their scroll queue!
      if (!force && currentDrops.length > 0 && feedScrollTopRef.current > 120) {
        try {
          const limit = options?.limit ?? 12;
          const data = await queryClient.fetchQuery<DropsPagePayload>({
            queryKey: queryKeys.feed(limit),
            queryFn: ({ signal }) =>
              fetchJsonWithAbort<DropsPagePayload>(
                `/api/drops?limit=${limit}&offset=0`,
                signal
              ),
            staleTime: 0,
          });
          if (!data) return;
          const existingIds = new Set(dropsRef.current.map((d) => d.id));
          const freshNew = sortDropsQueue(
            data.drops.filter((d) => !existingIds.has(d.id))
          );
          if (freshNew.length > 0) {
            setPendingNewDrops(freshNew);
          }
          feedFetchedAtRef.current = Date.now();
        } catch {
          // Keep current queue intact
        }
        return;
      }

      if (currentDrops.length === 0) {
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

        const ordered = sortDropsQueue(data.drops);
        setDrops(ordered);
        setPendingNewDrops([]);
        setHasMore(data.hasMore);
        setNextOffset(data.nextOffset);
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

  /**
   * Non-disruptive check for newly published stories (used on 5h resume & Realtime).
   * Never shifts the user's current scroll index; stages new stories into `pendingNewDrops`.
   */
  const checkForNewDrops = useCallback(
    async (limit = 12) => {
      if (dropsRef.current.length === 0) {
        await ensureFeedLoaded({ force: true, limit });
        return;
      }
      try {
        const data = await queryClient.fetchQuery<DropsPagePayload>({
          queryKey: queryKeys.feed(limit),
          queryFn: ({ signal }) =>
            fetchJsonWithAbort<DropsPagePayload>(
              `/api/drops?limit=${limit}&offset=0`,
              signal
            ),
          staleTime: 0,
        });
        if (!data) return;
        const existingIds = new Set(dropsRef.current.map((d) => d.id));
        const freshNew = sortDropsQueue(
          data.drops.filter((d) => !existingIds.has(d.id))
        );
        if (freshNew.length > 0) {
          setPendingNewDrops(freshNew);
        }
        feedFetchedAtRef.current = Date.now();
      } catch {
        // Ignore transient offline error on resume
      }
    },
    [ensureFeedLoaded, queryClient]
  );

  /** Prepends staged new drops cleanly when user taps "↑ N New Drops". */
  const applyPendingNewDrops = useCallback(() => {
    setPendingNewDrops((staged) => {
      if (staged.length === 0) return staged;
      setDrops((prev) => {
        const stagedIds = new Set(staged.map((d) => d.id));
        const kept = prev.filter((d) => !stagedIds.has(d.id));
        return [...staged, ...kept];
      });
      setNextOffset((prev) => prev + staged.length);
      return [];
    });
  }, []);

  // Recover cleanly when user returns to the PWA after backgrounding (even 5+ hours later)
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

      if (awayMs >= RESUME_CHECK_MS) {
        void checkForNewDrops();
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
  }, [checkForNewDrops]);

  const setFeedScrollTop = useCallback((top: number) => {
    feedScrollTopRef.current = top;
  }, []);

  return (
    <AppDataContext.Provider
      value={{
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
        feedScrollTop: feedScrollTopRef.current,
        setFeedScrollTop,
        resumeVersion,
        ensureFeedLoaded,
        checkForNewDrops,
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
