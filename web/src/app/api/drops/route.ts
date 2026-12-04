import { NextResponse, type NextRequest } from "next/server";

import { getPublishedDropsPage } from "@/lib/data/repository";
import { getActiveProfile } from "@/lib/session";
import type { DropSource } from "@/types/database";

const VALID_SOURCES = new Set<DropSource>([
  "hackernews",
  "arxiv",
  "github",
  "reddit",
  "anthropic",
  "rss",
  "friend",
]);

export async function GET(request: NextRequest) {
  const { searchParams } = new URL(request.url);
  const rawLimit = Number(searchParams.get("limit") || "5");
  const rawOffset = Number(searchParams.get("offset") || "0");
  const rawSource = searchParams.get("source") as DropSource | null;

  const limit = Number.isFinite(rawLimit) ? Math.max(1, Math.min(20, rawLimit)) : 5;
  const offset = Number.isFinite(rawOffset) ? Math.max(0, rawOffset) : 0;
  const source = rawSource && VALID_SOURCES.has(rawSource) ? rawSource : undefined;

  const profile = await getActiveProfile();
  const page = await getPublishedDropsPage(profile?.id ?? null, {
    limit,
    offset,
    source,
  });

  return NextResponse.json(page);
}
