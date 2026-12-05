"use client";

import { useState } from "react";
import Link from "next/link";
import { signIn, signOut, useSession } from "next-auth/react";
import {
  ArrowLeft,
  Bell,
  Check,
  ChevronRight,
  Compass,
  Heart,
  Image as ImageIcon,
  LogOut,
  Mail,
  Moon,
  Play,
  Share2,
  ShieldCheck,
  Sun,
  Type,
} from "lucide-react";

import { InstallAppSettingsRow } from "@/components/pwa/install-app-prompt";
import {
  usePreferences,
  type AppTheme,
  type ImageQualityOption,
  type TextSizeOption,
} from "@/components/settings/preferences-provider";
import { isAdminEmail } from "@/lib/auth/admin-policy";
import type { ConfiguredOAuthProviders } from "@/lib/auth/options";

interface OptionsClientProps {
  configuredProviders: ConfiguredOAuthProviders;
}

function GoogleBadge() {
  return (
    <svg viewBox="0 0 24 24" className="h-4 w-4" aria-hidden>
      <path
        fill="#EA4335"
        d="M12 10.2v3.9h5.4c-.2 1.3-1.5 3.8-5.4 3.8-3.3 0-6-2.7-6-6s2.7-6 6-6c1.9 0 3.1.8 3.8 1.5l2.6-2.5C16.7 3.3 14.6 2.4 12 2.4 6.7 2.4 2.4 6.7 2.4 12S6.7 21.6 12 21.6c6.9 0 9.6-4.8 9.6-7.3 0-.5-.1-.9-.1-1.3H12z"
      />
      <path
        fill="#34A853"
        d="M3.5 7.3l3.2 2.3C7.6 7.7 9.6 6.4 12 6.4c1.9 0 3.1.8 3.8 1.5l2.6-2.5C16.7 3.3 14.6 2.4 12 2.4c-3.7 0-6.9 2.1-8.5 4.9z"
      />
      <path
        fill="#FBBC05"
        d="M12 21.6c2.6 0 4.8-.9 6.4-2.3l-3-2.5c-.8.6-1.9 1.1-3.4 1.1-2.6 0-4.8-1.7-5.6-4.1l-3.2 2.5C4.9 19.4 8.2 21.6 12 21.6z"
      />
      <path
        fill="#4285F4"
        d="M21.5 13c.1-.4.1-.8.1-1.2 0-.6-.1-1.1-.2-1.6H12v3.9h5.4c-.3 1.2-1 2.2-2 2.9l3 2.5c1.8-1.6 3.1-4.1 3.1-6.5z"
      />
    </svg>
  );
}

function GitHubBadge() {
  return (
    <svg viewBox="0 0 24 24" className="h-4 w-4 fill-slate-900" aria-hidden>
      <path d="M12 2C6.48 2 2 6.58 2 12.23c0 4.52 2.87 8.35 6.84 9.7.5.09.68-.22.68-.49 0-.24-.01-1.05-.01-1.9-2.78.62-3.37-1.21-3.37-1.21-.45-1.18-1.11-1.49-1.11-1.49-.91-.64.07-.63.07-.63 1 .07 1.53 1.05 1.53 1.05.9 1.57 2.35 1.12 2.92.85.09-.66.35-1.12.64-1.38-2.22-.26-4.56-1.14-4.56-5.07 0-1.12.39-2.03 1.03-2.75-.1-.26-.45-1.3.1-2.72 0 0 .84-.27 2.75 1.05a9.35 9.35 0 0 1 5 0c1.91-1.32 2.75-1.05 2.75-1.05.55 1.42.2 2.46.1 2.72.64.72 1.03 1.63 1.03 2.75 0 3.94-2.34 4.81-4.57 5.06.36.32.68.94.68 1.9 0 1.37-.01 2.48-.01 2.82 0 .27.18.59.69.49A10.22 10.22 0 0 0 22 12.23C22 6.58 17.52 2 12 2z" />
    </svg>
  );
}

function LinkedInBadge() {
  return (
    <svg viewBox="0 0 24 24" className="h-4 w-4" aria-hidden>
      <path
        fill="#0A66C2"
        d="M20.45 20.45h-3.56v-5.57c0-1.33-.02-3.04-1.85-3.04-1.85 0-2.14 1.45-2.14 2.94v5.67H9.34V9h3.41v1.56h.05c.48-.9 1.64-1.85 3.37-1.85 3.6 0 4.27 2.37 4.27 5.45v6.29zM5.34 7.43a2.06 2.06 0 1 1 0-4.12 2.06 2.06 0 0 1 0 4.12zM7.12 20.45H3.56V9h3.56v11.45zM22.22 0H1.77C.79 0 0 .77 0 1.72v20.56C0 23.23.79 24 1.77 24h20.45c.98 0 1.78-.77 1.78-1.72V1.72C24 .77 23.2 0 22.22 0z"
      />
    </svg>
  );
}

export function OptionsClient({ configuredProviders }: OptionsClientProps) {
  const { data: session } = useSession();
  const sessionEmail = session?.user?.email?.toLowerCase() ?? null;
  const profile = sessionEmail
    ? {
        email: sessionEmail,
        display_name: session?.user?.name || sessionEmail.split("@")[0],
        avatar_url: session?.user?.image ?? null,
      }
    : null;
  const isAdmin = Boolean(sessionEmail && isAdminEmail(sessionEmail));
  const { preferences, updatePreferences } = usePreferences();
  const [sharedCopied, setSharedCopied] = useState(false);
  const [notifHint, setNotifHint] = useState<string | null>(null);

  const isLight = preferences.theme === "light";
  const isAmoled = preferences.theme === "amoled";
  const isNightMode = preferences.theme !== "light";

  const surfaceBg = isLight
    ? "bg-white text-slate-900"
    : isAmoled
    ? "bg-black text-slate-100"
    : "bg-[#0E1629] text-slate-100";

  const dividerColor = isLight ? "border-slate-200/90" : "border-white/[0.07]";
  const subTextColor = isLight ? "text-slate-500" : "text-slate-400";
  const selectClasses = isLight
    ? "bg-transparent text-sky-600 font-semibold text-sm focus:outline-none cursor-pointer"
    : "bg-transparent text-cyan-400 font-semibold text-sm focus:outline-none cursor-pointer";

  const handleQuickOAuth = (provider: "google" | "github" | "linkedin") => {
    if (configuredProviders[provider]) {
      void signIn(provider, { callbackUrl: "/settings" });
    } else {
      window.location.href = "/login";
    }
  };

  const handleToggleNightMode = () => {
    updatePreferences({ theme: isNightMode ? "light" : "dark" });
  };

  const handleToggleHdImages = () => {
    updatePreferences({
      imageQuality: preferences.imageQuality === "hd" ? "text-only" : "hd",
    });
  };

  const handleShareApp = async () => {
    const shareUrl = window.location.origin;
    try {
      if (navigator.share) {
        await navigator.share({
          title: "Daily Drop — Tech & AI Shorts",
          text: "Curated daily AI & engineering news shorts with Top News Audio.",
          url: shareUrl,
        });
      } else {
        await navigator.clipboard.writeText(shareUrl);
        setSharedCopied(true);
        setTimeout(() => setSharedCopied(false), 2000);
      }
    } catch {
      // Dismissed
    }
  };

  const handleNotificationCheck = async () => {
    if (typeof window === "undefined" || !("Notification" in window)) {
      setNotifHint("Browser notifications are not supported here.");
      return;
    }
    const perm = await Notification.requestPermission();
    setNotifHint(
      perm === "granted"
        ? "Notifications enabled for Daily Drop alerts!"
        : "Notification permission was not granted."
    );
  };

  return (
    <div className={`flex min-h-dvh flex-col ${surfaceBg}`}>
      {/* Top Options Bar (matching Inshorts Options header) */}
      <header
        className={`sticky top-0 z-20 flex h-14 items-center gap-3 border-b px-4 backdrop-blur-md ${dividerColor} ${
          isLight
            ? "bg-white/95"
            : isAmoled
            ? "bg-black/95"
            : "bg-[#0B1224]/95"
        }`}
      >
        <Link
          href="/"
          aria-label="Back to feed"
          className={`inline-flex h-9 w-9 items-center justify-center rounded-full transition ${
            isLight
              ? "text-slate-700 hover:bg-slate-100"
              : "text-slate-200 hover:bg-white/[0.08]"
          }`}
        >
          <ArrowLeft className="h-5 w-5" />
        </Link>
        <h1 className="text-[17px] font-bold tracking-tight">Settings</h1>
      </header>

      {/* Blue Gradient Banner ("Save Your Preferences" — inspired by Inshorts Options) */}
      <section className="bg-gradient-to-r from-[#3B82F6] via-[#2563EB] to-[#4F46E5] px-5 py-5 text-white shadow-md">
        {profile ? (
          <div className="flex items-center justify-between gap-3">
            <div className="flex items-center gap-3">
              {profile.avatar_url ? (
                <img
                  src={profile.avatar_url}
                  alt={profile.display_name}
                  className="h-12 w-12 rounded-full border-2 border-white/60 object-cover"
                />
              ) : (
                <div className="flex h-12 w-12 items-center justify-center rounded-full border-2 border-white/60 bg-white/20 text-lg font-bold">
                  {profile.display_name.slice(0, 1).toUpperCase()}
                </div>
              )}
              <div className="min-w-0">
                <p className="truncate text-base font-bold">
                  {profile.display_name}
                </p>
                <p className="truncate text-xs text-blue-100">{profile.email}</p>
              </div>
            </div>

            <div className="flex items-center gap-2">
              {isAdmin && (
                <Link
                  href="/admin"
                  className="inline-flex items-center gap-1 rounded-lg bg-white px-3 py-1.5 text-xs font-bold text-blue-700 shadow-sm"
                >
                  <ShieldCheck className="h-3.5 w-3.5" />
                  Admin
                </Link>
              )}
              <button
                type="button"
                onClick={() => void signOut({ callbackUrl: "/" })}
                className="inline-flex items-center gap-1 rounded-lg bg-white/15 px-3 py-1.5 text-xs font-semibold text-white backdrop-blur-sm hover:bg-white/25"
              >
                <LogOut className="h-3.5 w-3.5" />
                Out
              </button>
            </div>
          </div>
        ) : (
          <div>
            <h2 className="text-[18px] font-bold tracking-tight">
              Save Your Preferences
            </h2>
            <p className="mt-1 text-xs leading-relaxed text-blue-100">
              Sign in to save your likes, bookmarks &amp; join Squad Chat.
            </p>

            <div className="mt-4 flex items-center justify-between gap-3">
              <Link
                href="/login"
                className="rounded-lg bg-white px-5 py-2 text-sm font-bold text-blue-600 shadow-sm transition hover:bg-blue-50"
              >
                Sign In
              </Link>

              <div className="flex items-center gap-2">
                <button
                  type="button"
                  onClick={() => handleQuickOAuth("google")}
                  aria-label="Sign in with Google"
                  className="flex h-9 w-9 items-center justify-center rounded-full bg-white shadow-sm transition hover:scale-105"
                >
                  <GoogleBadge />
                </button>
                <button
                  type="button"
                  onClick={() => handleQuickOAuth("github")}
                  aria-label="Sign in with GitHub"
                  className="flex h-9 w-9 items-center justify-center rounded-full bg-white shadow-sm transition hover:scale-105"
                >
                  <GitHubBadge />
                </button>
                <button
                  type="button"
                  onClick={() => handleQuickOAuth("linkedin")}
                  aria-label="Sign in with LinkedIn"
                  className="flex h-9 w-9 items-center justify-center rounded-full bg-white shadow-sm transition hover:scale-105"
                >
                  <LinkedInBadge />
                </button>
              </div>
            </div>
          </div>
        )}
      </section>

      {/* Main Options List (Exact Inshorts clean divided rows) */}
      <div className="flex-1">
        {/* Notifications */}
        <button
          type="button"
          onClick={() => void handleNotificationCheck()}
          className={`flex w-full items-center justify-between border-b px-5 py-4 text-left transition ${dividerColor} ${
            isLight ? "hover:bg-slate-50" : "hover:bg-white/[0.03]"
          }`}
        >
          <div className="flex items-center gap-4">
            <Bell className={`h-5 w-5 ${subTextColor}`} />
            <div>
              <p className="text-[14.5px] font-medium">Notifications</p>
              <p className={`text-xs ${subTextColor}`}>
                {notifHint || "Alerts when fresh drops land"}
              </p>
            </div>
          </div>
          <ChevronRight className={`h-4 w-4 ${subTextColor}`} />
        </button>

        {/* HD Images Toggle + Quality Picker */}
        <div
          className={`flex items-center justify-between border-b px-5 py-4 ${dividerColor}`}
        >
          <div className="flex items-center gap-4">
            <ImageIcon className={`h-5 w-5 ${subTextColor}`} />
            <div>
              <p className="text-[14.5px] font-medium">HD Images</p>
              <p className={`text-xs ${subTextColor}`}>
                {preferences.imageQuality === "hd"
                  ? "High-resolution article banners"
                  : preferences.imageQuality === "standard"
                  ? "Balanced mode (lighter data)"
                  : "Data Saver (editorial cards only)"}
              </p>
            </div>
          </div>

          <div className="flex items-center gap-2.5">
            <select
              aria-label="Image quality mode"
              value={preferences.imageQuality}
              onChange={(e) =>
                updatePreferences({
                  imageQuality: e.target.value as ImageQualityOption,
                })
              }
              className={selectClasses}
            >
              <option value="hd" className="bg-[#0E1629] text-white">
                HD
              </option>
              <option value="standard" className="bg-[#0E1629] text-white">
                Standard
              </option>
              <option value="text-only" className="bg-[#0E1629] text-white">
                Data Saver
              </option>
            </select>

            <button
              type="button"
              role="switch"
              aria-checked={preferences.imageQuality === "hd"}
              onClick={handleToggleHdImages}
              className={`relative h-6 w-11 rounded-full transition-colors ${
                preferences.imageQuality === "hd"
                  ? "bg-blue-500"
                  : isLight
                  ? "bg-slate-300"
                  : "bg-slate-700"
              }`}
            >
              <span
                className={`absolute top-0.5 flex h-5 w-5 items-center justify-center rounded-full bg-white text-blue-600 shadow transition-transform ${
                  preferences.imageQuality === "hd" ? "left-5" : "left-0.5"
                }`}
              />
            </button>
          </div>
        </div>

        {/* Night Mode / Theme Selector */}
        <div
          className={`flex items-center justify-between border-b px-5 py-4 ${dividerColor}`}
        >
          <div className="flex items-center gap-4">
            {isNightMode ? (
              <Moon className="h-5 w-5 text-cyan-400" />
            ) : (
              <Sun className="h-5 w-5 text-amber-500" />
            )}
            <div>
              <p className="text-[14.5px] font-medium">Night Mode</p>
              <p className={`text-xs ${subTextColor}`}>
                For better readability at night
              </p>
            </div>
          </div>

          <div className="flex items-center gap-2.5">
            <select
              aria-label="Select theme"
              value={preferences.theme}
              onChange={(e) =>
                updatePreferences({ theme: e.target.value as AppTheme })
              }
              className={selectClasses}
            >
              <option value="dark" className="bg-[#0E1629] text-white">
                Navy Dark
              </option>
              <option value="amoled" className="bg-[#0E1629] text-white">
                AMOLED
              </option>
              <option value="light" className="bg-[#0E1629] text-white">
                Light
              </option>
            </select>

            <button
              type="button"
              role="switch"
              aria-checked={isNightMode}
              onClick={handleToggleNightMode}
              className={`relative h-6 w-11 rounded-full transition-colors ${
                isNightMode ? "bg-blue-500" : "bg-slate-300"
              }`}
            >
              <span
                className={`absolute top-0.5 flex h-5 w-5 items-center justify-center rounded-full bg-white shadow transition-transform ${
                  isNightMode ? "left-5 text-blue-600" : "left-0.5 text-amber-500"
                }`}
              >
                {isNightMode ? (
                  <Moon className="h-3 w-3" />
                ) : (
                  <Sun className="h-3 w-3" />
                )}
              </span>
            </button>
          </div>
        </div>

        {/* Audio Briefing Speed (Autoplay row equivalent) */}
        <div
          className={`flex items-center justify-between border-b px-5 py-4 ${dividerColor}`}
        >
          <div className="flex items-center gap-4">
            <Play className={`h-5 w-5 ${subTextColor}`} />
            <div>
              <p className="text-[14.5px] font-medium">Audio Speed</p>
              <p className={`text-xs ${subTextColor}`}>
                Top News narration pace
              </p>
            </div>
          </div>

          <select
            aria-label="Audio speed"
            value={preferences.audioSpeed}
            onChange={(e) =>
              updatePreferences({ audioSpeed: Number(e.target.value) })
            }
            className={selectClasses}
          >
            <option value={1} className="bg-[#0E1629] text-white">
              1.0x
            </option>
            <option value={1.25} className="bg-[#0E1629] text-white">
              1.25x
            </option>
            <option value={1.5} className="bg-[#0E1629] text-white">
              1.5x
            </option>
            <option value={1.75} className="bg-[#0E1629] text-white">
              1.75x
            </option>
          </select>
        </div>

        {/* Text Size */}
        <div
          className={`border-b px-5 py-4 ${dividerColor}`}
        >
          <div className="flex items-center justify-between">
            <div className="flex items-center gap-4">
              <Type className={`h-5 w-5 ${subTextColor}`} />
              <div>
                <p className="text-[14.5px] font-medium">Text Size</p>
                <p className={`text-xs ${subTextColor}`}>
                  Adjust summary readability
                </p>
              </div>
            </div>

            <select
              aria-label="Text size"
              value={preferences.textSize}
              onChange={(e) =>
                updatePreferences({
                  textSize: e.target.value as TextSizeOption,
                })
              }
              className={selectClasses}
            >
              <option value="small" className="bg-[#0E1629] text-white">
                Compact
              </option>
              <option value="medium" className="bg-[#0E1629] text-white">
                Standard
              </option>
              <option value="large" className="bg-[#0E1629] text-white">
                Large
              </option>
            </select>
          </div>

          <p
            className={`mt-2.5 rounded-xl border px-3 py-2 ${
              isLight
                ? "border-slate-200 bg-slate-50 text-slate-700"
                : "border-white/[0.06] bg-white/[0.03] text-slate-300"
            } ${
              preferences.textSize === "small"
                ? "text-[13px] leading-snug"
                : preferences.textSize === "large"
                ? "text-[16.5px] leading-relaxed"
                : "text-[14.5px] leading-relaxed"
            }`}
          >
            Live preview: Swipe through today&apos;s top AI &amp; tech shorts
            effortlessly.
          </p>
        </div>

        {/* Secondary Links Section (Inshorts bottom options rows) */}
        <div className="py-1">
          <InstallAppSettingsRow isLight={isLight} subTextColor={subTextColor} />

          <button
            type="button"
            onClick={() => void handleShareApp()}
            className={`flex w-full items-center justify-between px-5 py-3.5 text-left transition ${
              isLight ? "hover:bg-slate-50" : "hover:bg-white/[0.03]"
            }`}
          >
            <span className="flex items-center gap-4 text-[14.5px] font-medium">
              <Share2 className={`h-4 w-4 ${subTextColor}`} />
              Share this app
            </span>
            {sharedCopied && (
              <span className="inline-flex items-center gap-1 font-mono text-xs text-emerald-400">
                <Check className="h-3.5 w-3.5" />
                Copied!
              </span>
            )}
          </button>

          <Link
            href="/onboarding"
            className={`flex w-full items-center gap-4 px-5 py-3.5 text-[14.5px] font-medium transition ${
              isLight ? "hover:bg-slate-50" : "hover:bg-white/[0.03]"
            }`}
          >
            <Compass className={`h-4 w-4 ${subTextColor}`} />
            Replay Onboarding
          </Link>

          <Link
            href="/feedback"
            className={`flex w-full items-center justify-between px-5 py-3.5 text-[14.5px] font-medium transition ${
              isLight ? "hover:bg-slate-50" : "hover:bg-white/[0.03]"
            }`}
          >
            <span className="flex items-center gap-4">
              <Mail className={`h-4 w-4 ${subTextColor}`} />
              Send Feedback
            </span>
            <ChevronRight className={`h-4 w-4 ${subTextColor}`} />
          </Link>
        </div>
      </div>

      {/* Bottom Signature Footer */}
      <footer
        className={`border-t px-5 py-5 text-center ${dividerColor} ${
          isLight ? "bg-slate-50" : "bg-black/20"
        }`}
      >
        <p
          className={`inline-flex flex-wrap items-center justify-center gap-1.5 text-xs font-medium ${
            isLight ? "text-slate-600" : "text-slate-300"
          }`}
        >
          <span>Made with</span>
          <Heart className="h-3.5 w-3.5 fill-rose-500 text-rose-500" />
          <span>by</span>
          <a
            href="https://www.linkedin.com/in/shreyas-pathak-11s/"
            target="_blank"
            rel="noopener noreferrer"
            className={`font-bold underline-offset-2 hover:underline ${
              isLight ? "text-blue-600" : "text-cyan-400"
            }`}
          >
            Shreyas Pathak
          </a>
          <span>for tech enthusiasts</span>
        </p>
      </footer>
    </div>
  );
}

