import { NextResponse } from "next/server";

import type { OgPreview } from "@/types/database";

function extractMeta(html: string, keys: string[]): string | null {
  for (const key of keys) {
    const patterns = [
      new RegExp(
        `<meta[^>]+(?:property|name)=["']${key}["'][^>]+content=["']([^"']+)["']`,
        "i"
      ),
      new RegExp(
        `<meta[^>]+content=["']([^"']+)["'][^>]+(?:property|name)=["']${key}["']`,
        "i"
      ),
    ];
    for (const pattern of patterns) {
      const match = html.match(pattern);
      if (match?.[1]) {
        return match[1].trim();
      }
    }
  }
  return null;
}

function extractTitle(html: string): string | null {
  const match = html.match(/<title[^>]*>([^<]+)<\/title>/i);
  return match?.[1]?.trim() ?? null;
}

function decodeHtmlEntities(text: string): string {
  return text
    .replace(/&amp;/g, "&")
    .replace(/&quot;/g, '"')
    .replace(/&#39;/g, "'")
    .replace(/&lt;/g, "<")
    .replace(/&gt;/g, ">");
}

export async function POST(request: Request) {
  try {
    const body = (await request.json()) as { url?: string };
    const rawUrl = (body.url || "").trim();

    let parsed: URL;
    try {
      parsed = new URL(rawUrl);
      if (!["http:", "https:"].includes(parsed.protocol)) {
        throw new Error("Invalid protocol");
      }
    } catch {
      return NextResponse.json(
        { error: "Please enter a valid http/https URL." },
        { status: 400 }
      );
    }

    const fallback: OgPreview = {
      url: parsed.toString(),
      title: parsed.pathname !== "/"
        ? decodeURIComponent(parsed.pathname.split("/").filter(Boolean).pop() || parsed.hostname)
            .replace(/[-_]/g, " ")
            .replace(/\b\w/g, (c) => c.toUpperCase())
        : parsed.hostname,
      description: `Shared link from ${parsed.hostname}`,
      image: null,
      siteName: parsed.hostname.replace(/^www\./, ""),
    };

    const controller = new AbortController();
    const timeout = setTimeout(() => controller.abort(), 5000);

    try {
      const response = await fetch(parsed.toString(), {
        signal: controller.signal,
        headers: {
          "User-Agent": "DailyDropPreviewBot/1.0",
          Accept: "text/html,application/xhtml+xml",
        },
      });
      clearTimeout(timeout);

      if (!response.ok) {
        return NextResponse.json({ preview: fallback });
      }

      const html = (await response.text()).slice(0, 120000);
      const title = decodeHtmlEntities(
        extractMeta(html, ["og:title", "twitter:title"]) ||
          extractTitle(html) ||
          fallback.title
      );
      const description = decodeHtmlEntities(
        extractMeta(html, ["og:description", "twitter:description", "description"]) ||
          fallback.description
      );
      const rawImage = extractMeta(html, ["og:image", "twitter:image"]);
      const image = rawImage
        ? new URL(rawImage, parsed.origin).toString()
        : null;
      const siteName = decodeHtmlEntities(
        extractMeta(html, ["og:site_name"]) || fallback.siteName
      );

      return NextResponse.json({
        preview: {
          url: parsed.toString(),
          title,
          description,
          image,
          siteName,
        } satisfies OgPreview,
      });
    } catch {
      clearTimeout(timeout);
      return NextResponse.json({ preview: fallback });
    }
  } catch {
    return NextResponse.json(
      { error: "Could not parse preview request." },
      { status: 400 }
    );
  }
}

