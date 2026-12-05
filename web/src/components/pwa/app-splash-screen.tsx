"use client";

import { useEffect, useState } from "react";

import { usePreferences } from "@/components/settings/preferences-provider";

const SPLASH_SESSION_KEY = "daily-drop-splash-played";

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
    const fadeTimer = setTimeout(() => setFadingOut(true), 1350);
    const hideTimer = setTimeout(() => setVisible(false), 1780);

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
      aria-label="Loading Daily Drop"
      onClick={() => {
        setFadingOut(true);
        setTimeout(() => setVisible(false), 260);
      }}
      className={`fixed inset-0 z-[100] flex flex-col items-center justify-center px-6 transition-all duration-500 ${
        fadingOut ? "pointer-events-none scale-105 opacity-0" : "opacity-100"
      } ${
        isLight
          ? "bg-gradient-to-b from-[#F8FAFC] via-[#EFF6FF] to-[#F1F5F9] text-slate-900"
          : isAmoled
          ? "bg-black text-white"
          : "bg-gradient-to-b from-[#070C17] via-[#0B1120] to-[#0D162B] text-white"
      }`}
    >
      {/* Ambient neon glow */}
      <div
        aria-hidden
        className="pointer-events-none absolute h-72 w-72 rounded-full bg-gradient-to-tr from-cyan-500/25 via-violet-500/20 to-rose-500/20 blur-3xl"
      />

      {/* Circular Animated Logo Mark with Expanding Pulse Ring */}
      <div className="relative flex items-center justify-center">
        <span
          aria-hidden
          className="animate-dd-ring absolute h-24 w-24 rounded-full border-2 border-indigo-400/50"
        />
        <img
          src="/logo.png"
          alt="Daily Drop"
          className="animate-dd-logo relative z-10 h-24 w-24 rounded-full border border-white/20 object-cover shadow-[0_16px_44px_rgba(79,70,229,0.3)]"
        />
      </div>

      {/* Staggered Kinetic Wordmark */}
      <h1
        style={{ animationDelay: "180ms" }}
        className={`animate-dd-fade-up mt-6 text-2xl font-extrabold tracking-tight ${
          isLight ? "text-slate-900" : "text-white"
        }`}
      >
        Daily Drop
      </h1>

      <p
        style={{ animationDelay: "300ms" }}
        className={`animate-dd-fade-up mt-1 text-xs font-medium ${
          isLight ? "text-slate-500" : "text-slate-400"
        }`}
      >
        AI &amp; tech in 60 seconds
      </p>

      {/* Smooth Animated Progress Bar */}
      <div
        style={{ animationDelay: "420ms" }}
        className={`animate-dd-fade-up mt-8 h-1 w-40 overflow-hidden rounded-full ${
          isLight ? "bg-slate-200" : "bg-white/10"
        }`}
      >
        <div className="animate-dd-progress h-full w-full rounded-full bg-gradient-to-r from-cyan-400 via-violet-500 to-rose-400" />
      </div>
    </div>
  );
}

