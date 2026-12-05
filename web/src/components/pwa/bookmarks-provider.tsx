"use client";

import {
  createContext,
  useCallback,
  useContext,
  useEffect,
  useMemo,
  useState,
} from "react";

import type { DropWithMeta } from "@/types/database";

export interface SavedDropEntry {
  drop: DropWithMeta;
  savedAt: string;
}

interface BookmarksContextValue {
  savedDrops: SavedDropEntry[];
  isBookmarked: (dropId: string) => boolean;
  toggleBookmark: (drop: DropWithMeta) => boolean;
  removeBookmark: (dropId: string) => void;
  clearBookmarks: () => void;
}

const STORAGE_KEY = "dd_saved_drops_v1";

const BookmarksContext = createContext<BookmarksContextValue>({
  savedDrops: [],
  isBookmarked: () => false,
  toggleBookmark: () => false,
  removeBookmark: () => undefined,
  clearBookmarks: () => undefined,
});

function readStoredBookmarks(): SavedDropEntry[] {
  if (typeof window === "undefined") return [];
  try {
    const raw = window.localStorage.getItem(STORAGE_KEY);
    if (!raw) return [];
    const parsed = JSON.parse(raw);
    if (!Array.isArray(parsed)) return [];
    return parsed.filter(
      (item): item is SavedDropEntry =>
        Boolean(item && item.drop && typeof item.drop.id === "string")
    );
  } catch {
    return [];
  }
}

function writeStoredBookmarks(entries: SavedDropEntry[]): void {
  if (typeof window === "undefined") return;
  try {
    window.localStorage.setItem(STORAGE_KEY, JSON.stringify(entries.slice(0, 150)));
  } catch {
    // Ignore storage quota errors
  }
}

export function BookmarksProvider({ children }: { children: React.ReactNode }) {
  const [savedDrops, setSavedDrops] = useState<SavedDropEntry[]>([]);

  useEffect(() => {
    setSavedDrops(readStoredBookmarks());
  }, []);

  const savedIdSet = useMemo(
    () => new Set(savedDrops.map((entry) => entry.drop.id)),
    [savedDrops]
  );

  const isBookmarked = useCallback(
    (dropId: string) => savedIdSet.has(dropId),
    [savedIdSet]
  );

  const toggleBookmark = useCallback((drop: DropWithMeta): boolean => {
    let nowSaved = false;
    setSavedDrops((prev) => {
      const exists = prev.some((entry) => entry.drop.id === drop.id);
      let next: SavedDropEntry[];
      if (exists) {
        nowSaved = false;
        next = prev.filter((entry) => entry.drop.id !== drop.id);
      } else {
        nowSaved = true;
        next = [{ drop, savedAt: new Date().toISOString() }, ...prev];
      }
      writeStoredBookmarks(next);
      return next;
    });
    return nowSaved;
  }, []);

  const removeBookmark = useCallback((dropId: string) => {
    setSavedDrops((prev) => {
      const next = prev.filter((entry) => entry.drop.id !== dropId);
      writeStoredBookmarks(next);
      return next;
    });
  }, []);

  const clearBookmarks = useCallback(() => {
    setSavedDrops([]);
    writeStoredBookmarks([]);
  }, []);

  return (
    <BookmarksContext.Provider
      value={{
        savedDrops,
        isBookmarked,
        toggleBookmark,
        removeBookmark,
        clearBookmarks,
      }}
    >
      {children}
    </BookmarksContext.Provider>
  );
}

export function useBookmarks() {
  return useContext(BookmarksContext);
}
