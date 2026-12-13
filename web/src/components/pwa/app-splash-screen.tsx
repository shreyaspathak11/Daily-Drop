"use client";

import { useEffect, useState } from "react";

import { usePreferences } from "@/components/settings/preferences-provider";

const SPLASH_SESSION_KEY = "daily-drop-splash-played";

/**
 * Fast, fluid drop-to-logo startup splash inspired by jaronwhite/zrmozE.
 * Plays once per session and dismisses quickly (~900ms) so the PWA never feels hung.
 */
export function AppSplashScreen() {
  const { preferences } = usePreferences();
  const [visible, setVisible] = useState(false);
  const [fadingOut, setFadingOut] = useState(false);

  useEffect(() => {
    try {
      if (window.sessionStorage.getItem(SPLASH_SESSION_KEY) === "1") {
        return;
      }
      window.sessionStorage.setItem(SPLASH_SESSION_KEY, "1");
    } catch {
      // Proceed even if sessionStorage is unavailable
    }

    setVisible(true);
    const fadeTimer = setTimeout(() => setFadingOut(true), 780);
    const hideTimer = setTimeout(() => setVisible(false), 1080);

    return () => {
      clearTimeout(fadeTimer);
      clearTimeout(hideTimer);
    };
  }, []);

  if (!visible) {
    return null;
  }

  const isLight = preferences.theme === "light";
  const isAmoled = preferences.theme === "amoled";

  return (
    <div
      role="status"
      aria-label="Starting Daily Drop"
      onClick={() => {
        setFadingOut(true);
        setTimeout(() => setVisible(false), 200);
      }}
      className={`fixed inset-0 z-[100] flex flex-col items-center justify-center px-6 transition-all duration-300 ${
        fadingOut ? "pointer-events-none scale-105 opacity-0" : "opacity-100"
      } ${
        isLight
          ? "bg-gradient-to-b from-[#F8FAFC] via-[#EFF6FF] to-[#F1F5F9] text-slate-900"
          : isAmoled
          ? "bg-black text-white"
          : "bg-gradient-to-b from-[#070C17] via-[#0B1120] to-[#0D162B] text-white"
      }`}
    >
      {/* Fluid Drop Impact -> Expanding Splash Waves -> Brand Emblem Bloom */}
      <div className="relative flex h-32 w-32 items-center justify-center">
        {/* Expanding fluid splash rings */}
        <span
          aria-hidden
          className={`animate-dd-fluid-wave absolute h-20 w-20 rounded-full border-2 ${
            isLight ? "border-sky-500/70" : "border-cyan-400/75"
          }`}
        />
        <span
          aria-hidden
          className={`animate-dd-fluid-wave-2 absolute h-20 w-20 rounded-full border ${
            isLight ? "border-indigo-500/50" : "border-violet-400/60"
          }`}
        />

        {/* Initial falling upright fluid drop (never rotates/skews) */}
        <svg
          viewBox="0 0 36 48"
          aria-hidden
          className="animate-dd-fluid-drop absolute z-20 h-9 w-7 drop-shadow-[0_8px_20px_rgba(56,189,248,0.5)]"
        >
          <defs>
            <linearGradient id="ddSplashDropGrad" x1="0%" y1="0%" x2="100%" y2="100%">
              <stop offset="0%" stopColor="#38BDF8" />
              <stop offset="55%" stopColor="#3B82F6" />
              <stop offset="100%" stopColor="#6366F1" />
            </linearGradient>
          </defs>
          <path
            d="M18 2 C18 2 5 20 5 30 C5 37.2 10.8 43 18 43 C25.2 43 31 37.2 31 30 C31 20 18 2 18 2 Z"
            fill="url(#ddSplashDropGrad)"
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

        {/* Brand emblem blooming out of the splash */}
        <img
          src="/logo.png"
          alt="Daily Drop"
          className="animate-dd-fluid-logo relative z-10 h-20 w-20 rounded-full border border-white/25 object-cover shadow-[0_14px_40px_rgba(79,70,229,0.34)]"
        />
      </div>

      <h1
        style={{ animationDelay: "260ms" }}
        className={`animate-dd-fade-up mt-4 text-2xl font-extrabold tracking-tight ${
          isLight ? "text-slate-900" : "text-white"
        }`}
      >
        Daily Drop
      </h1>

      <p
        style={{ animationDelay: "340ms" }}
        className={`animate-dd-fade-up mt-1 text-xs font-medium ${
          isLight ? "text-slate-500" : "text-slate-400"
        }`}
      >
        AI &amp; tech in 60 seconds
      </p>
    </div>
  );
}
