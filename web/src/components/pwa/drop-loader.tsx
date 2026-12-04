"use client";

import { usePreferences } from "@/components/settings/preferences-provider";

interface DropLoaderProps {
  label?: string;
  compact?: boolean;
}

export function DropLoader({ label, compact = false }: DropLoaderProps) {
  const { preferences } = usePreferences();
  const isLight = preferences.theme === "light";

  const stageHeight = compact ? "h-12 w-12" : "h-20 w-20";
  const dropSize = compact ? "h-5 w-5" : "h-8 w-8";
  const rippleSize = compact ? "h-3 w-7" : "h-4 w-11";

  return (
    <div
      role="status"
      aria-live="polite"
      className="flex flex-col items-center justify-center gap-2.5 text-center"
    >
      <div
        className={`relative flex items-center justify-center ${stageHeight}`}
      >
        {/* Falling liquid droplet */}
        <svg
          viewBox="0 0 36 48"
          aria-hidden
          className={`animate-dd-drop relative z-10 drop-shadow-[0_4px_12px_rgba(56,189,248,0.45)] ${dropSize}`}
        >
          <defs>
            <linearGradient id="ddDropGrad" x1="0%" y1="0%" x2="100%" y2="100%">
              <stop offset="0%" stopColor={isLight ? "#2563EB" : "#38BDF8"} />
              <stop offset="55%" stopColor={isLight ? "#4F46E5" : "#60A5FA"} />
              <stop offset="100%" stopColor="#8B5CF6" />
            </linearGradient>
          </defs>
          <path
            d="M18 3 C18 3 5 20.5 5 30.5 C5 38 10.8 44 18 44 C25.2 44 31 38 31 30.5 C31 20.5 18 3 18 3 Z"
            fill="url(#ddDropGrad)"
          />
          <ellipse
            cx="13.5"
            cy="28"
            rx="2.6"
            ry="5"
            transform="rotate(-18 13.5 28)"
            fill="rgba(255,255,255,0.45)"
          />
        </svg>

        {/* Concentric splash ripples on impact */}
        <span
          aria-hidden
          className={`animate-dd-ripple absolute bottom-1.5 rounded-full border-2 ${rippleSize} ${
            isLight ? "border-blue-500/70" : "border-cyan-400/80"
          }`}
        />
        <span
          aria-hidden
          className={`animate-dd-ripple-delayed absolute bottom-1.5 rounded-full border ${rippleSize} ${
            isLight ? "border-violet-500/50" : "border-violet-400/60"
          }`}
        />
      </div>

      {label && (
        <p
          className={`font-semibold tracking-tight ${
            compact ? "text-xs" : "text-sm"
          } ${isLight ? "text-slate-600" : "text-slate-200"}`}
        >
          {label}
        </p>
      )}
    </div>
  );
}

