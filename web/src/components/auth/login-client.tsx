"use client";

import { useState } from "react";
import Link from "next/link";
import { useRouter } from "next/navigation";
import { signIn, signOut } from "next-auth/react";
import {
  AlertCircle,
  ArrowLeft,
  ArrowRight,
  Loader2,
  LogOut,
  ShieldCheck,
} from "lucide-react";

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
    <svg viewBox="0 0 24 24" className="h-5 w-5" aria-hidden>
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
    <svg viewBox="0 0 24 24" className="h-5 w-5 fill-current" aria-hidden>
      <path d="M12 2C6.48 2 2 6.58 2 12.23c0 4.52 2.87 8.35 6.84 9.7.5.09.68-.22.68-.49 0-.24-.01-1.05-.01-1.9-2.78.62-3.37-1.21-3.37-1.21-.45-1.18-1.11-1.49-1.11-1.49-.91-.64.07-.63.07-.63 1 .07 1.53 1.05 1.53 1.05.9 1.57 2.35 1.12 2.92.85.09-.66.35-1.12.64-1.38-2.22-.26-4.56-1.14-4.56-5.07 0-1.12.39-2.03 1.03-2.75-.1-.26-.45-1.3.1-2.72 0 0 .84-.27 2.75 1.05a9.35 9.35 0 0 1 5 0c1.91-1.32 2.75-1.05 2.75-1.05.55 1.42.2 2.46.1 2.72.64.72 1.03 1.63 1.03 2.75 0 3.94-2.34 4.81-4.57 5.06.36.32.68.94.68 1.9 0 1.37-.01 2.48-.01 2.82 0 .27.18.59.69.49A10.22 10.22 0 0 0 22 12.23C22 6.58 17.52 2 12 2z" />
    </svg>
  );
}

function LinkedInIcon() {
  return (
    <svg viewBox="0 0 24 24" className="h-5 w-5" aria-hidden>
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
      <div
        className={`flex min-h-[calc(100dvh-2rem)] flex-col items-center justify-center gap-4 text-center ${
          isLight
            ? "text-slate-900"
            : isAmoled
            ? "bg-black text-white"
            : "text-white"
        }`}
      >
        <div className="relative flex items-center justify-center">
          <span
            aria-hidden
            className={`animate-dd-ring absolute h-20 w-20 rounded-3xl border-2 ${
              isLight ? "border-blue-500/40" : "border-cyan-400/50"
            }`}
          />
          <img
            src="/logo.png"
            alt="Daily Drop"
            className="h-16 w-16 rounded-2xl border border-white/15 shadow-lg"
          />
        </div>
        <div className="flex items-center gap-2">
          <Loader2
            className={`h-4 w-4 animate-spin ${
              isLight ? "text-blue-600" : "text-cyan-400"
            }`}
          />
          <p
            className={`text-sm font-semibold ${
              isLight ? "text-slate-700" : "text-slate-200"
            }`}
          >
            Loading today&apos;s latest drops...
          </p>
        </div>
      </div>
    );
  }

  return (
    <div className="flex min-h-[calc(100dvh-2rem)] flex-col">
      <div className="mb-6 flex items-center justify-between">
        <Link
          href={fromOnboarding ? "/onboarding" : "/"}
          className={`inline-flex h-9 w-9 items-center justify-center rounded-full border transition ${
            isLight
              ? "border-slate-300 bg-white text-slate-700 hover:border-blue-400 hover:text-slate-900"
              : "border-white/10 bg-white/[0.05] text-slate-200 hover:border-cyan-400/40 hover:text-white"
          }`}
        >
          <ArrowLeft className="h-4 w-4" />
        </Link>
        <div className="flex items-center gap-2">
          <img
            src="/logo.png"
            alt="Daily Drop"
            className="h-6 w-6 rounded-lg border border-white/10 shadow-sm"
          />
          <span className="brand-gradient-text text-base font-extrabold tracking-tight">
            DAILY DROP
          </span>
        </div>
        <div className="w-9" />
      </div>

      <div
        className={`my-auto rounded-3xl p-6 ${
          isLight
            ? "border border-slate-200 bg-white shadow-[0_14px_36px_rgba(15,23,42,0.08)]"
            : "card-glow-border"
        }`}
      >
        {profile ? (
          <div className="space-y-5 text-center">
            {profile.avatar_url ? (
              <img
                src={profile.avatar_url}
                alt={profile.display_name}
                className="mx-auto h-16 w-16 rounded-full border-2 border-cyan-400/50 object-cover"
              />
            ) : (
              <div className="mx-auto flex h-16 w-16 items-center justify-center rounded-full border-2 border-cyan-400/50 bg-cyan-500/15 text-xl font-bold text-cyan-500">
                {profile.display_name.slice(0, 1).toUpperCase()}
              </div>
            )}

            <div>
              {isAdmin && (
                <div
                  className={`inline-flex items-center gap-1.5 rounded-full border px-3 py-0.5 font-mono text-[10px] font-bold uppercase tracking-wider ${
                    isLight
                      ? "border-emerald-200 bg-emerald-50 text-emerald-700"
                      : "border-emerald-400/30 bg-emerald-500/15 text-emerald-300"
                  }`}
                >
                  <ShieldCheck className="h-3.5 w-3.5" />
                  Admin
                </div>
              )}
              <h1
                className={`mt-2 text-xl font-bold ${
                  isLight ? "text-slate-900" : "text-white"
                }`}
              >
                {profile.display_name}
              </h1>
              <p
                className={`mt-0.5 font-mono text-xs ${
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
                  className="cta-gradient flex items-center justify-center gap-2 rounded-full py-3 text-sm font-extrabold text-slate-950 shadow-glow"
                >
                  <ShieldCheck className="h-4 w-4" />
                  Open Admin Control Center
                </Link>
              )}

              <Link
                href="/"
                className={`rounded-full border py-2.5 text-sm font-semibold ${
                  isLight
                    ? "border-slate-200 bg-slate-100 text-slate-800 hover:bg-slate-200"
                    : "border-white/15 bg-white/[0.06] text-white hover:bg-white/[0.1]"
                }`}
              >
                Back to Shorts
              </Link>

              <button
                type="button"
                onClick={() => void signOut({ callbackUrl: "/" })}
                className="inline-flex items-center justify-center gap-1.5 rounded-full border border-rose-400/35 bg-rose-500/10 py-2.5 text-xs font-semibold text-rose-500 hover:bg-rose-500/20"
              >
                <LogOut className="h-3.5 w-3.5" />
                Sign Out
              </button>
            </div>
          </div>
        ) : (
          <div className="text-center">
            <img
              src="/logo.png"
              alt="Daily Drop"
              className="mx-auto h-14 w-14 rounded-2xl border border-white/10 shadow-md"
            />

            <h1
              className={`mt-4 text-2xl font-bold tracking-tight ${
                isLight ? "text-slate-900" : "text-white"
              }`}
            >
              Sign in to Daily Drop
            </h1>
            <p
              className={`mt-1.5 text-sm leading-relaxed ${
                isLight ? "text-slate-600" : "text-slate-300"
              }`}
            >
              React, chat, and share tech news with the community.
            </p>

            {errorCode === "admin_only" && (
              <div
                className={`mt-4 flex items-start gap-2 rounded-2xl border p-3 text-left text-xs ${
                  isLight
                    ? "border-amber-300 bg-amber-50 text-amber-900"
                    : "border-amber-400/35 bg-amber-500/10 text-amber-100"
                }`}
              >
                <AlertCircle className="mt-0.5 h-4 w-4 shrink-0 text-amber-500" />
                <span>Sign in with the admin account to open Admin Control Center.</span>
              </div>
            )}

            <div className="mt-6 space-y-3">
              <button
                type="button"
                disabled={Boolean(loadingProvider)}
                onClick={() => void handleOAuthSignIn("google")}
                className={`flex w-full items-center justify-center gap-3 rounded-2xl border px-4 py-3.5 text-sm font-semibold shadow-sm transition active:scale-[0.99] disabled:opacity-60 ${
                  isLight
                    ? "border-slate-300 bg-white text-slate-900 hover:bg-slate-50"
                    : "border-white/15 bg-white text-slate-900 hover:bg-slate-100"
                }`}
              >
                <GoogleIcon />
                {loadingProvider === "google"
                  ? "Signing in..."
                  : "Continue with Google"}
              </button>

              <button
                type="button"
                disabled={Boolean(loadingProvider)}
                onClick={() => void handleOAuthSignIn("github")}
                className={`flex w-full items-center justify-center gap-3 rounded-2xl border px-4 py-3.5 text-sm font-semibold transition active:scale-[0.99] disabled:opacity-60 ${
                  isLight
                    ? "border-slate-800 bg-slate-900 text-white hover:bg-slate-800"
                    : "border-white/15 bg-[#1B2438] text-white hover:border-white/30 hover:bg-[#222E47]"
                }`}
              >
                <GitHubIcon />
                {loadingProvider === "github"
                  ? "Signing in..."
                  : "Continue with GitHub"}
              </button>

              <button
                type="button"
                disabled={Boolean(loadingProvider)}
                onClick={() => void handleOAuthSignIn("linkedin")}
                className={`flex w-full items-center justify-center gap-3 rounded-2xl border px-4 py-3.5 text-sm font-semibold transition active:scale-[0.99] disabled:opacity-60 ${
                  isLight
                    ? "border-[#0A66C2]/30 bg-[#EEF5FC] text-[#0A66C2] hover:bg-[#E1EFFB]"
                    : "border-[#0A66C2]/50 bg-[#0D1E38] text-white hover:border-[#38BDF8]/60 hover:bg-[#112748]"
                }`}
              >
                <LinkedInIcon />
                {loadingProvider === "linkedin"
                  ? "Signing in..."
                  : "Continue with LinkedIn"}
              </button>
            </div>

            {providerNotice && (
              <p
                className={`mt-4 rounded-xl border px-3.5 py-2.5 text-xs ${
                  isLight
                    ? "border-blue-200 bg-blue-50 text-blue-800"
                    : "border-cyan-400/30 bg-cyan-500/10 text-cyan-100"
                }`}
              >
                {providerNotice}
              </p>
            )}

            <button
              type="button"
              disabled={openingFeed || Boolean(loadingProvider)}
              onClick={handleContinueToShorts}
              className={`mt-5 inline-flex items-center justify-center gap-1.5 text-xs font-semibold transition disabled:opacity-50 ${
                isLight
                  ? "text-slate-500 hover:text-blue-600"
                  : "text-slate-400 hover:text-cyan-300"
              }`}
            >
              <span>Skip for now — Browse Shorts</span>
              <ArrowRight className="h-3.5 w-3.5" />
            </button>
          </div>
        )}
      </div>
    </div>
  );
}
