import { ImageResponse } from "next/og";
import type { NextRequest } from "next/server";

import {
  createServerSupabaseClient,
  createServiceSupabaseClient,
} from "@/lib/supabase/server";

interface CoverPalette {
  bgStart: string;
  bgEnd: string;
  orbPrimary: string;
  orbSecondary: string;
  accent: string;
  badgeText: string;
  label: string;
}

function resolveCoverPalette(
  source: string,
  tags: string[],
  title: string
): CoverPalette {
  const haystack = `${title} ${tags.join(" ")}`.toLowerCase();

  if (
    /india|sarvam|krutrim|bharatgen|bengaluru|meity|indiaai/.test(haystack)
  ) {
    return {
      bgStart: "#0B132B",
      bgEnd: "#172554",
      orbPrimary: "rgba(249, 115, 22, 0.42)",
      orbSecondary: "rgba(16, 185, 129, 0.36)",
      accent: "#FB923C",
      badgeText: "#FFEDD5",
      label: "INDIA AI",
    };
  }

  if (source === "arxiv" || /paper|research|benchmark|arxiv/.test(haystack)) {
    return {
      bgStart: "#130F26",
      bgEnd: "#1E1B4B",
      orbPrimary: "rgba(244, 63, 94, 0.40)",
      orbSecondary: "rgba(139, 92, 246, 0.42)",
      accent: "#FB7185",
      badgeText: "#FFE4E6",
      label: "RESEARCH PAPER",
    };
  }

  if (source === "github" || /open[- ]source|github|repo|rust/.test(haystack)) {
    return {
      bgStart: "#0B1120",
      bgEnd: "#1E1B4B",
      orbPrimary: "rgba(139, 92, 246, 0.46)",
      orbSecondary: "rgba(56, 189, 248, 0.35)",
      accent: "#A78BFA",
      badgeText: "#EDE9FE",
      label: "OPEN SOURCE",
    };
  }

  if (/nvidia|gpu|cuda|chip|silicon|hardware|blackwell|rubin/.test(haystack)) {
    return {
      bgStart: "#071A17",
      bgEnd: "#0F172A",
      orbPrimary: "rgba(16, 185, 129, 0.45)",
      orbSecondary: "rgba(56, 189, 248, 0.34)",
      accent: "#34D399",
      badgeText: "#D1FAE5",
      label: "AI HARDWARE",
    };
  }

  if (source === "anthropic" || /claude|anthropic/.test(haystack)) {
    return {
      bgStart: "#1C1412",
      bgEnd: "#1E1B3A",
      orbPrimary: "rgba(245, 158, 11, 0.42)",
      orbSecondary: "rgba(236, 72, 153, 0.28)",
      accent: "#FBBF24",
      badgeText: "#FEF3C7",
      label: "ANTHROPIC",
    };
  }

  return {
    bgStart: "#090F24",
    bgEnd: "#172554",
    orbPrimary: "rgba(56, 189, 248, 0.44)",
    orbSecondary: "rgba(99, 102, 241, 0.42)",
    accent: "#38BDF8",
    badgeText: "#E0F2FE",
    label:
      source === "hackernews"
        ? "HACKER NEWS"
        : source === "reddit"
        ? "COMMUNITY SIGNAL"
        : "AI & TECH",
  };
}

function getHostname(url: string): string {
  try {
    return new URL(url).hostname.replace(/^www\./, "");
  } catch {
    return "dailydrop.dev";
  }
}

export async function GET(
  _request: NextRequest,
  context: { params: Promise<{ id: string }> }
) {
  const { id } = await context.params;
  const supabase =
    createServiceSupabaseClient() ?? (await createServerSupabaseClient());

  let title = "Daily Drop — 60-Second AI & Tech News";
  let source = "rss";
  let tags: string[] = ["AI", "TECH"];
  let domain = "dailydrop.dev";

  if (supabase && id) {
    const { data } = await supabase
      .from("drops")
      .select("title, source, tags, url")
      .eq("id", id)
      .maybeSingle();

    if (data) {
      title = String(data.title || title);
      source = String(data.source || source);
      tags = Array.isArray(data.tags) && data.tags.length > 0 ? data.tags.slice(0, 3) : tags;
      domain = getHostname(String(data.url || ""));
    }
  }

  const palette = resolveCoverPalette(source, tags, title);
  const displayTitle =
    title.length > 96 ? `${title.slice(0, 93).trimEnd()}...` : title;

  // Deterministic bar heights from drop ID so every story gets unique visual artwork
  const seed = id.split("").reduce((acc, ch) => acc + ch.charCodeAt(0), 17);
  const barHeights = Array.from({ length: 7 }, (_, i) => {
    const raw = ((seed * (i + 3) * 29) % 130) + 46;
    return Math.min(185, raw);
  });

  const response = new ImageResponse(
    (
      <div
        style={{
          width: "1200px",
          height: "675px",
          display: "flex",
          flexDirection: "column",
          justifyContent: "space-between",
          padding: "56px 64px",
          position: "relative",
          overflow: "hidden",
          background: `linear-gradient(135deg, ${palette.bgStart} 0%, ${palette.bgEnd} 100%)`,
          fontFamily: "sans-serif",
          color: "#F8FAFC",
        }}
      >
        {/* Ambient primary glow orb */}
        <div
          style={{
            position: "absolute",
            right: "-90px",
            top: "-110px",
            width: "520px",
            height: "520px",
            borderRadius: "9999px",
            background: `radial-gradient(circle, ${palette.orbPrimary} 0%, rgba(0,0,0,0) 70%)`,
          }}
        />

        {/* Ambient secondary glow orb */}
        <div
          style={{
            position: "absolute",
            left: "-120px",
            bottom: "-140px",
            width: "480px",
            height: "480px",
            borderRadius: "9999px",
            background: `radial-gradient(circle, ${palette.orbSecondary} 0%, rgba(0,0,0,0) 70%)`,
          }}
        />

        {/* Subtle geometric signal rings + bars on the right */}
        <div
          style={{
            position: "absolute",
            right: "64px",
            top: "145px",
            width: "270px",
            height: "270px",
            borderRadius: "36px",
            border: "1px solid rgba(255,255,255,0.14)",
            background: "rgba(15, 23, 42, 0.36)",
            display: "flex",
            alignItems: "flex-end",
            justifyContent: "center",
            gap: "16px",
            padding: "36px 28px",
          }}
        >
          {barHeights.map((h, idx) => (
            <div
              key={idx}
              style={{
                width: "20px",
                height: `${h}px`,
                borderRadius: "9999px",
                background:
                  idx % 2 === 0
                    ? `linear-gradient(180deg, ${palette.accent} 0%, rgba(255,255,255,0.18) 100%)`
                    : "linear-gradient(180deg, rgba(255,255,255,0.75) 0%, rgba(255,255,255,0.12) 100%)",
              }}
            />
          ))}
        </div>

        {/* Top Row: Category Badge & Source Domain */}
        <div
          style={{
            display: "flex",
            alignItems: "center",
            justifyContent: "space-between",
            width: "100%",
          }}
        >
          <div
            style={{
              display: "flex",
              alignItems: "center",
              gap: "12px",
              padding: "10px 20px",
              borderRadius: "9999px",
              background: "rgba(255,255,255,0.10)",
              border: "1px solid rgba(255,255,255,0.18)",
              fontSize: "20px",
              fontWeight: 700,
              letterSpacing: "1.6px",
              color: palette.badgeText,
            }}
          >
            <div
              style={{
                width: "12px",
                height: "12px",
                borderRadius: "9999px",
                background: palette.accent,
              }}
            />
            {palette.label}
          </div>

          <div
            style={{
              fontSize: "20px",
              fontWeight: 600,
              color: "rgba(226, 232, 240, 0.78)",
            }}
          >
            {domain}
          </div>
        </div>

        {/* Center-Left Editorial Headline */}
        <div
          style={{
            display: "flex",
            flexDirection: "column",
            maxWidth: "780px",
            marginTop: "24px",
          }}
        >
          <div
            style={{
              fontSize: "52px",
              fontWeight: 800,
              lineHeight: 1.15,
              letterSpacing: "-1.2px",
              color: "#FFFFFF",
            }}
          >
            {displayTitle}
          </div>
        </div>

        {/* Bottom Row: Tags + Daily Drop Brand Signature */}
        <div
          style={{
            display: "flex",
            alignItems: "center",
            justifyContent: "space-between",
            width: "100%",
          }}
        >
          <div style={{ display: "flex", gap: "12px" }}>
            {tags.map((tag) => (
              <div
                key={tag}
                style={{
                  padding: "8px 18px",
                  borderRadius: "9999px",
                  background: "rgba(15, 23, 42, 0.55)",
                  border: "1px solid rgba(255,255,255,0.18)",
                  fontSize: "19px",
                  fontWeight: 700,
                  color: palette.accent,
                }}
              >
                #{String(tag).toUpperCase()}
              </div>
            ))}
          </div>

          <div
            style={{
              display: "flex",
              alignItems: "center",
              gap: "10px",
              fontSize: "22px",
              fontWeight: 800,
              letterSpacing: "-0.4px",
              color: "rgba(248, 250, 252, 0.9)",
            }}
          >
            <div
              style={{
                width: "14px",
                height: "14px",
                borderRadius: "9999px",
                background: palette.accent,
              }}
            />
            DAILY DROP
          </div>
        </div>
      </div>
    ),
    {
      width: 1200,
      height: 675,
    }
  );

  response.headers.set(
    "Cache-Control",
    "public, max-age=86400, s-maxage=604800, stale-while-revalidate=86400"
  );
  return response;
}
