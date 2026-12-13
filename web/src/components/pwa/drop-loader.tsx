"use client";

import { usePreferences } from "@/components/settings/preferences-provider";

interface DropLoaderProps {
  label?: string;
  sublabel?: string;
  compact?: boolean;
}

/**
 * Pure CSS water-drop & multi-ring surface ripple loader inspired by abehjat/oXMENv.
 */
export function DropLoader({
  label,
  sublabel,
  compact = false,
}: DropLoaderProps) {
  const { preferences } = usePreferences();
  const isLight = preferences.theme === "light";

  const stageSize = compact ? "h-12 w-16" : "h-24 w-28";
  const dropSize = compact ? "h-4 w-4" : "h-6 w-6";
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
        {/* Falling teardrop with glossy highlight */}
        <span
          aria-hidden
          className={`animate-dd-drop relative z-20 block shadow-[0_6px_18px_rgba(56,189,248,0.45)] ${dropSize} ${
            isLight
              ? "bg-gradient-to-br from-sky-500 via-blue-600 to-indigo-600"
              : "bg-gradient-to-br from-cyan-300 via-sky-400 to-indigo-500"
          }`}
          style={{ borderRadius: "0 50% 50% 50%" }}
        >
          <span className="absolute left-1/3 top-1/3 h-1.5 w-1.5 rounded-full bg-white/60" />
        </span>

        {/* Micro splash beads on impact */}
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
