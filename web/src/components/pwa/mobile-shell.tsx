"use client";

import Link from "next/link";
import { usePathname } from "next/navigation";
import {
  LayoutGrid,
  LogIn,
  Plus,
  Settings,
  ShieldCheck,
  Users,
} from "lucide-react";

import { AppSplashScreen } from "@/components/pwa/app-splash-screen";
import { InstallAppHeaderButton } from "@/components/pwa/install-app-prompt";
import { usePreferences } from "@/components/settings/preferences-provider";

interface MobileShellProps {
  children: React.ReactNode;
  hideHeader?: boolean;
  hideBottomNav?: boolean;
  fullBleed?: boolean;
  userDisplayName?: string | null;
  userAvatarUrl?: string | null;
  isAdmin?: boolean;
}

export function MobileShell({
  children,
  hideHeader = false,
  hideBottomNav = false,
  fullBleed = false,
  userDisplayName,
  userAvatarUrl,
  isAdmin = false,
}: MobileShellProps) {
  const pathname = usePathname();
  const { preferences } = usePreferences();

  const isLight = preferences.theme === "light";
  const isAmoled = preferences.theme === "amoled";

  const outerBg = isLight
    ? "bg-slate-200 text-slate-900"
    : isAmoled
    ? "bg-black text-slate-100"
    : "bg-[#070C17] text-slate-100";

  const frameBg = isLight
    ? "border-slate-300 bg-[#F1F5F9]"
    : isAmoled
    ? "border-white/[0.08] bg-black"
    : "border-white/[0.05] bg-[#090F1E]";

  const headerBg = isLight
    ? "border-slate-200 bg-white/95"
    : isAmoled
    ? "border-white/[0.08] bg-black/95"
    : "border-white/[0.06] bg-[#090F1E]/95";

  const navBg = isLight
    ? "border-slate-200 bg-white/95"
    : isAmoled
    ? "border-white/[0.08] bg-black/95"
    : "border-white/[0.08] bg-[#0B1224]/95";

  return (
    <div className={`relative min-h-dvh transition-colors ${outerBg}`}>
      <AppSplashScreen />
      {!isLight && !isAmoled && (
        <div
          aria-hidden
          className="pointer-events-none fixed inset-x-0 top-0 h-48 bg-[radial-gradient(ellipse_at_top,rgba(56,189,248,0.12),rgba(139,92,246,0.06)_45%,transparent_75%)]"
        />
      )}

      <div
        className={`relative mx-auto flex min-h-dvh w-full max-w-[440px] flex-col border-x transition-colors ${frameBg}`}
      >
        {!hideHeader && (
          <header
            className={`sticky top-0 z-20 flex h-14 shrink-0 items-center justify-between border-b px-4 backdrop-blur-md transition-colors ${headerBg}`}
          >
            <Link href="/" className="flex items-center gap-2">
              <img
                src="/logo.png"
                alt="Daily Drop"
                className="h-7 w-7 rounded-lg border border-white/10 shadow-sm"
              />
              <span className="brand-gradient-text text-[17px] font-extrabold tracking-tight">
                DAILY DROP
              </span>
            </Link>

            <div className="flex items-center gap-2">
              <InstallAppHeaderButton isLight={isLight} />
              {isAdmin && (
                <Link
                  href="/admin"
                  title="Admin Control Center"
                  className={`inline-flex items-center gap-1 rounded-full border px-2.5 py-1 font-mono text-[10px] font-bold transition ${
                    isLight
                      ? "border-emerald-300 bg-emerald-50 text-emerald-700 hover:bg-emerald-100"
                      : "border-emerald-400/35 bg-emerald-500/15 text-emerald-400 hover:bg-emerald-500/25"
                  }`}
                >
                  <ShieldCheck className="h-3 w-3" />
                  ADMIN
                </Link>
              )}

              {userDisplayName ? (
                <Link
                  href="/login"
                  className={`inline-flex items-center gap-1.5 rounded-full border py-1 pl-1 pr-2.5 text-xs font-medium transition ${
                    isLight
                      ? "border-slate-200 bg-slate-100 text-slate-800 hover:border-blue-400"
                      : "border-white/12 bg-white/[0.05] text-slate-200 hover:border-cyan-400/40 hover:text-white"
                  }`}
                >
                  {userAvatarUrl ? (
                    <img
                      src={userAvatarUrl}
                      alt={userDisplayName}
                      className="h-5 w-5 rounded-full object-cover"
                    />
                  ) : (
                    <span className="flex h-5 w-5 items-center justify-center rounded-full bg-cyan-500/25 text-[10px] font-bold text-cyan-500">
                      {userDisplayName.slice(0, 1).toUpperCase()}
                    </span>
                  )}
                  <span className="max-w-[76px] truncate">
                    {userDisplayName.split(" ")[0]}
                  </span>
                </Link>
              ) : (
                <Link
                  href="/login"
                  className={`inline-flex items-center gap-1.5 rounded-full border px-2.5 py-1 text-xs font-semibold transition ${
                    isLight
                      ? "border-blue-500/30 bg-blue-50 text-blue-600 hover:bg-blue-100"
                      : "border-cyan-400/35 bg-cyan-500/15 text-cyan-200 hover:bg-cyan-500/25"
                  }`}
                >
                  <LogIn className="h-3.5 w-3.5" />
                  Sign In
                </Link>
              )}

              <Link
                href="/settings"
                prefetch
                aria-label="Open Settings and Options"
                title="Options & Settings"
                className={`inline-flex h-8 w-8 items-center justify-center rounded-full border transition ${
                  isLight
                    ? "border-slate-200 bg-slate-100 text-slate-700 hover:border-blue-400 hover:text-blue-600"
                    : "border-white/12 bg-white/[0.05] text-slate-200 hover:border-cyan-400/50 hover:text-cyan-300"
                }`}
              >
                <Settings className="h-4 w-4" />
              </Link>
            </div>
          </header>
        )}

        <main
          className={`flex-1 ${
            fullBleed
              ? "overflow-hidden p-0"
              : `px-4 ${hideBottomNav ? "pb-6" : "pb-24"} pt-4`
          }`}
        >
          {children}
        </main>

        {!hideBottomNav && (
          <nav
            aria-label="Primary Navigation"
            className={`fixed bottom-0 left-1/2 z-30 flex h-[66px] w-full max-w-[440px] -translate-x-1/2 items-center justify-around border-t px-6 backdrop-blur-xl transition-colors ${navBg}`}
          >
            <Link
              href="/"
              className={`flex flex-col items-center gap-0.5 text-[11px] font-medium transition ${
                pathname === "/"
                  ? isLight
                    ? "text-blue-600"
                    : "text-cyan-400"
                  : isLight
                  ? "text-slate-500 hover:text-slate-800"
                  : "text-slate-400 hover:text-slate-200"
              }`}
            >
              <LayoutGrid className="h-5 w-5" />
              <span>Feed</span>
            </Link>

            <Link
              href="/submit"
              aria-label="Submit a link"
              className="flex flex-col items-center gap-0.5"
            >
              <span className="flex h-10 w-10 items-center justify-center rounded-full bg-gradient-to-tr from-violet-500 via-cyan-400 to-sky-300 text-slate-950 shadow-[0_0_18px_rgba(56,189,248,0.4)] transition active:scale-95">
                <Plus className="h-5 w-5 stroke-[2.8]" />
              </span>
              <span
                className={`text-[10px] font-semibold ${
                  pathname === "/submit"
                    ? isLight
                      ? "text-blue-600"
                      : "text-cyan-300"
                    : isLight
                    ? "text-slate-600"
                    : "text-slate-300"
                }`}
              >
                Submit
              </span>
            </Link>

            <Link
              href="/activity"
              className={`flex flex-col items-center gap-0.5 text-[11px] font-medium transition ${
                pathname === "/activity"
                  ? isLight
                    ? "text-blue-600"
                    : "text-cyan-400"
                  : isLight
                  ? "text-slate-500 hover:text-slate-800"
                  : "text-slate-400 hover:text-slate-200"
              }`}
            >
              <Users className="h-5 w-5" />
              <span>Activity</span>
            </Link>
          </nav>
        )}
      </div>
    </div>
  );
}
