"use client";

import { useState } from "react";
import Link from "next/link";
import { useRouter } from "next/navigation";
import { signIn, signOut } from "next-auth/react";
import {
  AlertCircle,
  ArrowLeft,
  LogOut,
  ShieldCheck,
  Zap,
} from "lucide-react";

import { DropLoader } from "@/components/pwa/drop-loader";
import { usePreferences } from "@/components/settings/preferences-provider";
import type { ConfiguredOAuthProviders } from "@/lib/auth/options";
import type { Profile } from "@/types/database";

interface LoginClientProps {
  profile: Profile | null;
  isAdmin: boolean;
  configuredProviders: ConfiguredOAuthProviders;
  errorCode?: string | null;
  fromOnboarding?: boolean;
  callbackUrl: string;
}

function GoogleIcon() {
  return (
    <svg viewBox="0 0 24 24" className="h-[18px] w-[18px]" aria-hidden>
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

function GitHubIcon() {
  return (
    <svg viewBox="0 0 24 24" className="h-[18px] w-[18px] fill-current" aria-hidden>
      <path d="M12 2C6.48 2 2 6.58 2 12.23c0 4.52 2.87 8.35 6.84 9.7.5.09.68-.22.68-.49 0-.24-.01-1.05-.01-1.9-2.78.62-3.37-1.21-3.37-1.21-.45-1.18-1.11-1.49-1.11-1.49-.91-.64.07-.63.07-.63 1 .07 1.53 1.05 1.53 1.05.9 1.57 2.35 1.12 2.92.85.09-.66.35-1.12.64-1.38-2.22-.26-4.56-1.14-4.56-5.07 0-1.12.39-2.03 1.03-2.75-.1-.26-.45-1.3.1-2.72 0 0 .84-.27 2.75 1.05a9.35 9.35 0 0 1 5 0c1.91-1.32 2.75-1.05 2.75-1.05.55 1.42.2 2.46.1 2.72.64.72 1.03 1.63 1.03 2.75 0 3.94-2.34 4.81-4.57 5.06.36.32.68.94.68 1.9 0 1.37-.01 2.48-.01 2.82 0 .27.18.59.69.49A10.22 10.22 0 0 0 22 12.23C22 6.58 17.52 2 12 2z" />
    </svg>
  );
}

function LinkedInIcon() {
  return (
    <svg viewBox="0 0 24 24" className="h-[18px] w-[18px]" aria-hidden>
      <path
        fill="#0A66C2"
        d="M20.45 20.45h-3.56v-5.57c0-1.33-.02-3.04-1.85-3.04-1.85 0-2.14 1.45-2.14 2.94v5.67H9.34V9h3.41v1.56h.05c.48-.9 1.64-1.85 3.37-1.85 3.6 0 4.27 2.37 4.27 5.45v6.29zM5.34 7.43a2.06 2.06 0 1 1 0-4.12 2.06 2.06 0 0 1 0 4.12zM7.12 20.45H3.56V9h3.56v11.45zM22.22 0H1.77C.79 0 0 .77 0 1.72v20.56C0 23.23.79 24 1.77 24h20.45c.98 0 1.78-.77 1.78-1.72V1.72C24 .77 23.2 0 22.22 0z"
      />
    </svg>
  );
}

export function LoginClient({
  profile,
  isAdmin,
  configuredProviders,
  errorCode,
  fromOnboarding = false,
  callbackUrl,
}: LoginClientProps) {
  const router = useRouter();
  const { preferences } = usePreferences();
  const [loadingProvider, setLoadingProvider] = useState<string | null>(null);
  const [openingFeed, setOpeningFeed] = useState(false);
  const [providerNotice, setProviderNotice] = useState<string | null>(null);

  const isLight = preferences.theme === "light";
  const isAmoled = preferences.theme === "amoled";

  const surfaceClass = isLight
    ? "bg-[#F8FAFC] text-slate-900 dd-dot-matrix-light"
    : isAmoled
    ? "bg-black text-white dd-dot-matrix-dark"
    : "bg-[#090F1E] text-white dd-dot-matrix-dark";

  const handleContinueToShorts = () => {
    if (openingFeed) return;
    setOpeningFeed(true);
    document.cookie = "dd_onboarded=1; path=/; max-age=31536000; samesite=lax";
    document.cookie = "dd_auth_seen=1; path=/; max-age=31536000; samesite=lax";
    router.replace("/");
  };

  const handleOAuthSignIn = async (provider: "google" | "github" | "linkedin") => {
    setProviderNotice(null);
    document.cookie = "dd_onboarded=1; path=/; max-age=31536000; samesite=lax";
    document.cookie = "dd_auth_seen=1; path=/; max-age=31536000; samesite=lax";

    if (!configuredProviders[provider]) {
      setProviderNotice("This sign-in method is currently unavailable.");
      return;
    }

    setLoadingProvider(provider);
    await signIn(provider, { callbackUrl });
  };

  if (openingFeed) {
    return (
      <div className={`flex min-h-dvh flex-col items-center justify-center px-6 ${surfaceClass}`}>
        <DropLoader label="Opening Daily Drop..." />
      </div>
    );
  }

  return (
    <div className={`relative flex min-h-dvh flex-col px-6 pb-8 pt-5 ${surfaceClass}`}>
      {/* Subtle top-center ambient glow */}
      <div
        aria-hidden
        className="pointer-events-none absolute inset-x-0 top-12 mx-auto h-56 w-56 rounded-full bg-gradient-to-tr from-indigo-500/20 via-sky-400/15 to-violet-500/20 blur-3xl"
      />

      {/* Minimal Top Back Button */}
      <div className="relative z-10 flex items-center justify-between">
        <Link
          href={fromOnboarding ? "/onboarding" : "/"}
          aria-label="Back"
          className={`inline-flex h-9 w-9 items-center justify-center rounded-full transition ${
            isLight
              ? "text-slate-600 hover:bg-slate-200/70 hover:text-slate-900"
              : "text-slate-300 hover:bg-white/10 hover:text-white"
          }`}
        >
          <ArrowLeft className="h-5 w-5" />
        </Link>
        <div className="w-9" />
      </div>

      {/* Edge-to-Edge Centered Auth Stack */}
      <div className="relative z-10 my-auto flex flex-col items-center py-6 text-center">
        {profile ? (
          <div className="w-full max-w-[340px] space-y-5">
            {profile.avatar_url ? (
              <img
                src={profile.avatar_url}
                alt={profile.display_name}
                className="mx-auto h-20 w-20 rounded-full border-2 border-indigo-400/50 object-cover shadow-md"
              />
            ) : (
              <div className="mx-auto flex h-20 w-20 items-center justify-center rounded-full border-2 border-indigo-400/50 bg-indigo-500/15 text-2xl font-bold text-indigo-500">
                {profile.display_name.slice(0, 1).toUpperCase()}
              </div>
            )}

            <div>
              {isAdmin && (
                <div
                  className={`inline-flex items-center gap-1 rounded-full border px-2.5 py-0.5 text-[11px] font-semibold ${
                    isLight
                      ? "border-emerald-200 bg-emerald-50 text-emerald-700"
                      : "border-emerald-400/30 bg-emerald-500/15 text-emerald-300"
                  }`}
                >
                  <ShieldCheck className="h-3.5 w-3.5" />
                  Admin
                </div>
              )}
              <h1 className="mt-2 text-2xl font-bold tracking-tight">
                {profile.display_name}
              </h1>
              <p
                className={`mt-1 text-xs ${
                  isLight ? "text-slate-500" : "text-slate-400"
                }`}
              >
                {profile.email}
              </p>
            </div>

            {errorCode === "admin_only" && !isAdmin && (
              <div className="flex items-start gap-2 rounded-2xl border border-rose-400/35 bg-rose-500/10 p-3 text-left text-xs text-rose-500">
                <AlertCircle className="mt-0.5 h-4 w-4 shrink-0 text-rose-500" />
                <span>Admin Control Center is restricted to the app owner.</span>
              </div>
            )}

            <div className="flex flex-col gap-2.5 pt-2">
              {isAdmin && (
                <Link
                  href="/admin"
                  className="flex items-center justify-center gap-2 rounded-full bg-gradient-to-r from-[#6366F1] via-[#4F46E5] to-[#3B82F6] py-3.5 text-sm font-bold text-white shadow-[0_8px_24px_rgba(79,70,229,0.3)]"
                >
                  <ShieldCheck className="h-4 w-4" />
                  Admin Control Center
                </Link>
              )}

              <Link
                href="/"
                className={`rounded-full border py-3 text-sm font-semibold transition ${
                  isLight
                    ? "border-slate-300 bg-white text-slate-900 hover:bg-slate-50"
                    : "border-white/15 bg-white/[0.06] text-white hover:bg-white/[0.1]"
                }`}
              >
                Back to Feed
              </Link>

              <button
                type="button"
                onClick={() => void signOut({ callbackUrl: "/" })}
                className="inline-flex items-center justify-center gap-1.5 rounded-full border border-rose-400/35 bg-rose-500/10 py-3 text-xs font-semibold text-rose-500 transition hover:bg-rose-500/20"
              >
                <LogOut className="h-3.5 w-3.5" />
                Sign Out
              </button>
            </div>
          </div>
        ) : (
          <div className="w-full max-w-[340px]">
            {/* Circular Glowing Daily Drop Icon */}
            <div className="relative mx-auto flex h-20 w-20 items-center justify-center">
              <span
                aria-hidden
                className="absolute inset-0 rounded-full bg-gradient-to-tr from-indigo-500/40 via-sky-400/35 to-violet-500/40 blur-xl"
              />
              <img
                src="/logo.png"
                alt="Daily Drop"
                className="relative z-10 h-20 w-20 rounded-full border border-white/25 object-cover shadow-[0_12px_32px_rgba(79,70,229,0.35)]"
              />
            </div>

            <h1 className="mt-6 text-[26px] font-extrabold tracking-tight">
              Join Daily Drop
            </h1>
            <p
              className={`mt-1.5 text-sm ${
                isLight ? "text-slate-500" : "text-slate-400"
              }`}
            >
              React, discuss, and share tech drops.
            </p>

            {errorCode === "admin_only" && (
              <div
                className={`mt-5 flex items-start gap-2 rounded-2xl border p-3 text-left text-xs ${
                  isLight
                    ? "border-amber-300 bg-amber-50 text-amber-900"
                    : "border-amber-400/35 bg-amber-500/10 text-amber-100"
                }`}
              >
                <AlertCircle className="mt-0.5 h-4 w-4 shrink-0 text-amber-500" />
                <span>Sign in with the admin account to open Admin Control Center.</span>
              </div>
            )}

            <div className="mt-8 space-y-3">
              {/* Primary Full-Pill Periwinkle-Indigo Gradient CTA */}
              <button
                type="button"
                disabled={Boolean(loadingProvider)}
                onClick={() => void handleOAuthSignIn("google")}
                className="flex w-full items-center justify-center gap-3 rounded-full bg-gradient-to-r from-[#6366F1] via-[#4F46E5] to-[#3B82F6] px-5 py-3.5 text-sm font-bold text-white shadow-[0_10px_28px_rgba(79,70,229,0.32)] transition hover:brightness-105 active:scale-[0.98] disabled:opacity-60"
              >
                <span className="flex h-6 w-6 items-center justify-center rounded-full bg-white">
                  <GoogleIcon />
                </span>
                <span>
                  {loadingProvider === "google"
                    ? "Signing in..."
                    : "Continue with Google"}
                </span>
              </button>

              {configuredProviders.github && (
                <button
                  type="button"
                  disabled={Boolean(loadingProvider)}
                  onClick={() => void handleOAuthSignIn("github")}
                  className={`flex w-full items-center justify-center gap-2.5 rounded-full border px-5 py-3 text-sm font-semibold transition active:scale-[0.98] disabled:opacity-60 ${
                    isLight
                      ? "border-slate-300 bg-white text-slate-900 hover:bg-slate-50"
                      : "border-white/15 bg-white/[0.06] text-white hover:bg-white/[0.1]"
                  }`}
                >
                  <GitHubIcon />
                  <span>
                    {loadingProvider === "github"
                      ? "Signing in..."
                      : "Continue with GitHub"}
                  </span>
                </button>
              )}

              {configuredProviders.linkedin && (
                <button
                  type="button"
                  disabled={Boolean(loadingProvider)}
                  onClick={() => void handleOAuthSignIn("linkedin")}
                  className={`flex w-full items-center justify-center gap-2.5 rounded-full border px-5 py-3 text-sm font-semibold transition active:scale-[0.98] disabled:opacity-60 ${
                    isLight
                      ? "border-slate-300 bg-white text-slate-900 hover:bg-slate-50"
                      : "border-white/15 bg-white/[0.06] text-white hover:bg-white/[0.1]"
                  }`}
                >
                  <LinkedInIcon />
                  <span>
                    {loadingProvider === "linkedin"
                      ? "Signing in..."
                      : "Continue with LinkedIn"}
                  </span>
                </button>
              )}
            </div>

            {providerNotice && (
              <p
                className={`mt-4 rounded-xl border px-3.5 py-2 text-xs ${
                  isLight
                    ? "border-indigo-200 bg-indigo-50 text-indigo-800"
                    : "border-cyan-400/30 bg-cyan-500/10 text-cyan-100"
                }`}
              >
                {providerNotice}
              </p>
            )}

            {/* OR Divider */}
            <div className="my-6 flex items-center gap-3">
              <span
                className={`h-px flex-1 ${
                  isLight ? "bg-slate-200" : "bg-white/10"
                }`}
              />
              <span
                className={`text-[11px] font-semibold tracking-wider ${
                  isLight ? "text-slate-400" : "text-slate-500"
                }`}
              >
                OR
              </span>
              <span
                className={`h-px flex-1 ${
                  isLight ? "bg-slate-200" : "bg-white/10"
                }`}
              />
            </div>

            {/* Full-Pill Skip Button */}
            <button
              type="button"
              disabled={openingFeed || Boolean(loadingProvider)}
              onClick={handleContinueToShorts}
              className={`flex w-full items-center justify-center gap-2 rounded-full border px-5 py-3.5 text-sm font-semibold transition active:scale-[0.98] disabled:opacity-50 ${
                isLight
                  ? "border-slate-300 bg-white text-slate-800 hover:border-indigo-300 hover:text-indigo-700"
                  : "border-white/15 bg-white/[0.04] text-slate-100 hover:border-cyan-400/40 hover:bg-white/[0.08]"
              }`}
            >
              <Zap className="h-4 w-4 text-amber-500" />
              <span>Skip for now</span>
            </button>

            <p
              className={`mt-5 text-center text-[11.5px] ${
                isLight ? "text-slate-500" : "text-slate-400"
              }`}
            >
              By continuing, you agree to our{" "}
              <Link
                href="/privacy"
                className={`font-semibold underline underline-offset-2 ${
                  isLight
                    ? "text-indigo-600 hover:text-indigo-700"
                    : "text-cyan-300 hover:text-cyan-200"
                }`}
              >
                Privacy Policy
              </Link>
              .
            </p>
          </div>
        )}
      </div>
    </div>
  );
}
