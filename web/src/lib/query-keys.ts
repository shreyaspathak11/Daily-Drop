export const queryKeys = {
  feed: (limit: number) => ["drops", "feed", limit] as const,
  activity: () => ["community", "activity"] as const,
  gameToday: (editionDate: string) => ["game", "today", editionDate] as const,
};

const DEFAULT_TIMEOUT_MS = 10_000;

export async function fetchJsonWithAbort<T>(
  url: string,
  outerSignal?: AbortSignal,
  timeoutMs = DEFAULT_TIMEOUT_MS
): Promise<T> {
  const controller = new AbortController();
  const timer = setTimeout(() => controller.abort(), timeoutMs);

  const forwardAbort = () => controller.abort();
  if (outerSignal) {
    if (outerSignal.aborted) {
      clearTimeout(timer);
      controller.abort();
    } else {
      outerSignal.addEventListener("abort", forwardAbort, { once: true });
    }
  }

  try {
    const response = await fetch(url, {
      cache: "no-store",
      signal: controller.signal,
    });
    if (!response.ok) {
      throw new Error(`Request failed (${response.status}) for ${url}`);
    }
    return (await response.json()) as T;
  } finally {
    clearTimeout(timer);
    if (outerSignal) {
      outerSignal.removeEventListener("abort", forwardAbort);
    }
  }
}
