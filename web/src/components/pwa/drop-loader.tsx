"use client";

import { useId } from "react";

import { usePreferences } from "@/components/settings/preferences-provider";

interface DropLoaderProps {
  label?: string;
  sublabel?: string;
  compact?: boolean;
}

/**
 * Pure upright falling teardrop + multi-ring concentric surface ripple loader.
 */
export function DropLoader({
  label,
  sublabel,
  compact = false,
}: DropLoaderProps) {
  const { preferences } = usePreferences();
  const gradientId = useId();
  const isLight = preferences.theme === "light";

  const stageSize = compact ? "h-12 w-16" : "h-24 w-28";
  const dropSize = compact ? "h-5 w-4" : "h-8 w-6";
  const rippleSize = compact ? "h-4 w-8" : "h-7 w-14";

  return (
    <div
      role="status"
      aria-live="polite"
      className="flex flex-col items-center justify-center gap-2 text-center"
    >
      <div
        className={`relative flex items-center justify-center ${stageSize}`}
      >
        {/* Upright SVG teardrop: falls straight down with zero rotation skew */}
        <svg
          viewBox="0 0 36 48"
          aria-hidden
          className={`animate-dd-drop relative z-20 drop-shadow-[0_6px_14px_rgba(56,189,248,0.45)] ${dropSize}`}
        >
          <defs>
            <linearGradient
              id={gradientId}
              x1="0%"
              y1="0%"
              x2="100%"
              y2="100%"
            >
              <stop offset="0%" stopColor={isLight ? "#0EA5E9" : "#67E8F9"} />
              <stop offset="52%" stopColor={isLight ? "#2563EB" : "#38BDF8"} />
              <stop offset="100%" stopColor="#6366F1" />
            </linearGradient>
          </defs>
          <path
            d="M18 2 C18 2 5 20 5 30 C5 37.2 10.8 43 18 43 C25.2 43 31 37.2 31 30 C31 20 18 2 18 2 Z"
            fill={`url(#${gradientId})`}
          />
          <ellipse
            cx="13.5"
            cy="28"
            rx="2.4"
            ry="4.8"
            transform="rotate(-16 13.5 28)"
            fill="rgba(255,255,255,0.48)"
          />
        </svg>

        {/* Subtle splash beads popping on impact */}
        {!compact && (
          <>
            <span
              aria-hidden
              className={`animate-dd-bead-left absolute bottom-4 z-10 h-1.5 w-1.5 rounded-full ${
                isLight ? "bg-sky-500" : "bg-cyan-300"
              }`}
            />
            <span
              aria-hidden
              className={`animate-dd-bead-right absolute bottom-4 z-10 h-1.5 w-1.5 rounded-full ${
                isLight ? "bg-indigo-500" : "bg-violet-300"
              }`}
            />
          </>
        )}

        {/* Three concentric expanding surface ripples */}
        <span
          aria-hidden
          className={`animate-dd-ripple absolute bottom-1 rounded-full border-solid ${rippleSize} ${
            isLight ? "border-sky-500/80" : "border-cyan-400/90"
          }`}
        />
        <span
          aria-hidden
          className={`animate-dd-ripple-delayed absolute bottom-1 rounded-full border-solid ${rippleSize} ${
            isLight ? "border-indigo-500/65" : "border-indigo-400/75"
          }`}
        />
        <span
          aria-hidden
          className={`animate-dd-ripple-third absolute bottom-1 rounded-full border-solid ${rippleSize} ${
            isLight ? "border-violet-400/45" : "border-sky-300/45"
          }`}
        />
      </div>

      {label && (
        <p
          className={`font-semibold tracking-tight ${
            compact ? "text-xs" : "text-sm"
          } ${isLight ? "text-slate-700" : "text-slate-100"}`}
        >
          {label}
        </p>
      )}

      {sublabel && !compact && (
        <p
          className={`max-w-[240px] text-[11.5px] leading-relaxed ${
            isLight ? "text-slate-500" : "text-slate-400"
          }`}
        >
          {sublabel}
        </p>
      )}
    </div>
  );
}
