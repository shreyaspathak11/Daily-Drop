import { ImageResponse } from "next/og";

export const runtime = "edge";
export const alt = "Daily Drop — 60-Second AI & Tech News Shorts";
export const size = { width: 1200, height: 630 };
export const contentType = "image/png";

export default function OpenGraphImage() {
  return new ImageResponse(
    (
      <div
        style={{
          width: "100%",
          height: "100%",
          display: "flex",
          flexDirection: "column",
          justifyContent: "space-between",
          padding: "56px 64px",
          background:
            "radial-gradient(circle at 85% 15%, rgba(56,189,248,0.28), transparent 45%), radial-gradient(circle at 15% 85%, rgba(139,92,246,0.28), transparent 45%), linear-gradient(135deg, #070C17 0%, #0F172A 55%, #0B1120 100%)",
          color: "#F8FAFC",
          fontFamily: "sans-serif",
        }}
      >
        {/* Top Brand Row */}
        <div style={{ display: "flex", alignItems: "center", justifyContent: "space-between" }}>
          <div style={{ display: "flex", alignItems: "center", gap: "16px" }}>
            <div
              style={{
                width: "54px",
                height: "54px",
                borderRadius: "16px",
                background: "linear-gradient(135deg, #38BDF8 0%, #8B5CF6 100%)",
                display: "flex",
                alignItems: "center",
                justifyContent: "center",
                fontSize: "28px",
                fontWeight: 900,
                color: "#090F1E",
              }}
            >
              D
            </div>
            <div style={{ display: "flex", flexDirection: "column" }}>
              <span
                style={{
                  fontSize: "30px",
                  fontWeight: 900,
                  letterSpacing: "-0.02em",
                  color: "#38BDF8",
                }}
              >
                DAILY DROP
              </span>
              <span
                style={{
                  fontSize: "14px",
                  fontWeight: 700,
                  letterSpacing: "0.14em",
                  color: "#94A3B8",
                }}
              >
                AI &amp; TECH NEWS SHORTS
              </span>
            </div>
          </div>

          <div
            style={{
              display: "flex",
              alignItems: "center",
              gap: "10px",
              padding: "10px 20px",
              borderRadius: "999px",
              border: "1px solid rgba(56,189,248,0.4)",
              background: "rgba(56,189,248,0.12)",
              fontSize: "18px",
              fontWeight: 700,
              color: "#7DD3FC",
            }}
          >
            LIVE DAILY BRIEFING
          </div>
        </div>

        {/* Main Headline & Pitch */}
        <div style={{ display: "flex", flexDirection: "column", gap: "20px", maxWidth: "980px" }}>
          <div
            style={{
              fontSize: "62px",
              fontWeight: 900,
              lineHeight: 1.08,
              letterSpacing: "-0.03em",
              color: "#FFFFFF",
            }}
          >
            Today&apos;s AI &amp; Tech Breakthroughs in 60-Second Shorts.
          </div>
          <div
            style={{
              fontSize: "26px",
              lineHeight: 1.4,
              color: "#CBD5E1",
            }}
          >
            Curated live from Anthropic, OpenAI, Reddit, GitHub, HackerNews &amp; arXiv —
            summarized in 3 plain-English points with audio &amp; community chat.
          </div>
        </div>

        {/* Bottom Feature Pills */}
        <div style={{ display: "flex", alignItems: "center", gap: "16px" }}>
          {[
            "3-Point Plain-English Shorts",
            "Top 5 News Audio + Transcript",
            "Contribute Stories & Squad Chat",
          ].map((label) => (
            <div
              key={label}
              style={{
                display: "flex",
                alignItems: "center",
                padding: "12px 22px",
                borderRadius: "999px",
                border: "1px solid rgba(255,255,255,0.14)",
                background: "rgba(255,255,255,0.06)",
                fontSize: "19px",
                fontWeight: 700,
                color: "#E2E8F0",
              }}
            >
              {label}
            </div>
          ))}
        </div>
      </div>
    ),
    { ...size }
  );
}

