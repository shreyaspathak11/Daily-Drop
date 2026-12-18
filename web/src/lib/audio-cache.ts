"use client";

import { getTodayEditionKey } from "@/lib/constants";

export interface CachedBriefingMetadata {
  scriptText: string;
  audioUrl: string | null;
  wordTimings: Array<{
    text: string;
    offsetMs: number;
    durationMs: number;
    charStart: number;
    charEnd: number;
  }>;
}

const META_STORAGE_PREFIX = "dd_audio_meta_v2_";
const AUDIO_CACHE_PREFIX = "dd-audio-";

function getTodayAudioCacheName(): string {
  return `${AUDIO_CACHE_PREFIX}${getTodayEditionKey()}`;
}

function getMetaStorageKey(): string {
  return `${META_STORAGE_PREFIX}${getTodayEditionKey()}`;
}

/**
 * Purges previous days' localStorage metadata and Cache Storage MP3 buckets
 * so device storage stays tiny and always reflects today's edition.
 */
export async function pruneOldAudioCaches(): Promise<void> {
  if (typeof window === "undefined") return;
  const todayMetaKey = getMetaStorageKey();
  try {
    for (let i = window.localStorage.length - 1; i >= 0; i -= 1) {
      const key = window.localStorage.key(i);
      if (key && key.startsWith(META_STORAGE_PREFIX) && key !== todayMetaKey) {
        window.localStorage.removeItem(key);
      }
    }
  } catch {
    // Ignore storage access errors
  }

  if ("caches" in window) {
    try {
      const todayBucket = getTodayAudioCacheName();
      const names = await window.caches.keys();
      await Promise.all(
        names
          .filter((name) => name.startsWith(AUDIO_CACHE_PREFIX) && name !== todayBucket)
          .map((name) => window.caches.delete(name))
      );
    } catch {
      // Ignore Cache Storage errors in private browsing
    }
  }
}

export function readTodayBriefingMeta(
  cacheKey: string
): CachedBriefingMetadata | null {
  if (typeof window === "undefined") return null;
  try {
    const raw = window.localStorage.getItem(getMetaStorageKey());
    if (!raw) return null;
    const map = JSON.parse(raw) as Record<string, CachedBriefingMetadata>;
    const entry = map?.[cacheKey];
    if (entry && typeof entry.scriptText === "string" && entry.scriptText.trim()) {
      return entry;
    }
  } catch {
    // Ignore corrupt cache
  }
  return null;
}

export function writeTodayBriefingMeta(
  cacheKey: string,
  meta: CachedBriefingMetadata
): void {
  if (typeof window === "undefined") return;
  try {
    const key = getMetaStorageKey();
    const raw = window.localStorage.getItem(key);
    const map: Record<string, CachedBriefingMetadata> = raw ? JSON.parse(raw) : {};
    map[cacheKey] = meta;
    window.localStorage.setItem(key, JSON.stringify(map));
  } catch {
    // Ignore quota errors
  }
}

function buildCacheRequestUrl(cacheKey: string): string {
  return `${window.location.origin}/__dd_audio_cache__/${encodeURIComponent(cacheKey)}`;
}

/**
 * Returns a local `blob:` Object URL from today's Cache Storage in <15ms if already saved.
 * Caller is responsible for revoking the Object URL when finished.
 */
export async function getCachedAudioBlobUrl(
  cacheKey: string
): Promise<string | null> {
  if (typeof window === "undefined" || !("caches" in window)) return null;
  try {
    const cache = await window.caches.open(getTodayAudioCacheName());
    const match = await cache.match(buildCacheRequestUrl(cacheKey));
    if (!match) return null;
    const blob = await match.blob();
    if (!blob || blob.size < 1024) return null;
    return URL.createObjectURL(blob);
  } catch {
    return null;
  }
}

/**
 * Downloads & saves today's MP3 silently in the background AFTER progressive playback
 * has already started, so every repeat play today starts instantaneously from local disk!
 */
const inflightCacheSaves = new Set<string>();

export async function cacheAudioInBackground(
  cacheKey: string,
  remoteUrl: string
): Promise<void> {
  if (
    typeof window === "undefined" ||
    !("caches" in window) ||
    !remoteUrl ||
    remoteUrl.startsWith("blob:") ||
    remoteUrl.startsWith("data:")
  ) {
    return;
  }

  const dedupKey = `${getTodayAudioCacheName()}:${cacheKey}`;
  if (inflightCacheSaves.has(dedupKey)) return;
  inflightCacheSaves.add(dedupKey);

  try {
    const cache = await window.caches.open(getTodayAudioCacheName());
    const reqUrl = buildCacheRequestUrl(cacheKey);
    const existing = await cache.match(reqUrl);
    if (existing) return;

    const response = await fetch(remoteUrl);
    if (!response.ok) return;
    const contentType = response.headers.get("content-type") || "";
    if (!contentType.includes("audio") && !remoteUrl.endsWith(".mp3")) return;

    await cache.put(reqUrl, response.clone());
  } catch {
    // Silently ignore background cache errors (never interrupt playback)
  } finally {
    inflightCacheSaves.delete(dedupKey);
  }
}
