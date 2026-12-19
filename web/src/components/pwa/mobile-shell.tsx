"use client";

import { useState } from "react";
import Link from "next/link";
import { usePathname, useRouter } from "next/navigation";
import { useSession } from "next-auth/react";
import {
  Bookmark,
  Gamepad2,
  Headphones,
  Newspaper,
  Plus,
  Settings,
  ShieldCheck,
  Users,
} from "lucide-react";

import { useAppData } from "@/components/pwa/app-data-provider";
import { AppSplashScreen } from "@/components/pwa/app-splash-screen";
import { AudioBriefingPlayer } from "@/components/pwa/audio-briefing-player";
import { useBookmarks } from "@/components/pwa/bookmarks-provider";
import { CatchTheDropModal } from "@/components/pwa/catch-the-drop-modal";
import { SignInPromptDialog } from "@/components/pwa/sign-in-prompt-dialog";
import { usePreferences } from "@/components/settings/preferences-provider";
import { useDailyGameQuery } from "@/hooks/use-daily-queries";
import { isAdminEmail } from "@/lib/auth/admin-policy";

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
  const router = useRouter();
  const { data: session, status: sessionStatus } = useSession();
  const { preferences } = usePreferences();
  const { savedDrops } = useBookmarks();
  const { drops } = useAppData();
  const { data: dailyGame } = useDailyGameQuery(!hideHeader);

  const [audioOpen, setAudioOpen] = useState(false);
  const [autoPlaySignal, setAutoPlaySignal] = useState(0);
  const [gameOpen, setGameOpen] = useState(false);
  const [signInPromptOpen, setSignInPromptOpen] = useState(false);

  const gameStreak = dailyGame?.stats?.streak ?? 0;
  const isSignedIn = sessionStatus === "authenticated";

  const resolvedIsAdmin =
    isAdmin || Boolean(session?.user?.email && isAdminEmail(session.user.email));

  // Keep optional props accepted for backwards compatibility
  void userDisplayName;
  void userAvatarUrl;

  const openShellAudio = () => {
    if (!isSignedIn) {
      setSignInPromptOpen(true);
      return;
    }
    setAudioOpen(true);
    setAutoPlaySignal((n) => n + 1);
  };

  const isLight = preferences.theme === "light";
  const isAmoled = preferences.theme === "amoled";

  const outerBg = isLight
    ? "bg-slate-200 text-slate-900"
    : isAmoled
    ? "bg-black text-slate-100"
    : "bg-[#070C17] text-slate-100";

  const frameBg = isLight
    ? "border-slate-300/80 bg-[#F8FAFC]"
    : isAmoled
    ? "border-white/[0.08] bg-black"
    : "border-white/[0.05] bg-[#090F1E]";

  const headerBg = isLight
    ? "border-slate-200/80 bg-white/[0.98]"
    : isAmoled
    ? "border-white/[0.08] bg-black/[0.98]"
    : "border-white/[0.06] bg-[#090F1E]/[0.98]";

  const navBg = isLight
    ? "border-slate-200/90 bg-white/[0.98]"
    : isAmoled
    ? "border-white/[0.08] bg-black/[0.98]"
    : "border-white/[0.08] bg-[#0B1224]/[0.98]";

  const isFeedActive = pathname === "/";
  const isSavedActive = pathname === "/saved";
  const isDropActive = pathname === "/submit";
  const isActivityActive = pathname === "/activity";

  return (
    <div className={`relative min-h-dvh transition-colors ${outerBg}`}>
      <AppSplashScreen />

      <div
        className={`relative mx-auto flex min-h-dvh w-full max-w-[440px] flex-col border-x transition-colors ${frameBg}`}
      >
        {!hideHeader && (
          <header
            style={{ paddingTop: "env(safe-area-inset-top, 0px)" }}
            className={`sticky top-0 z-20 flex min-h-14 shrink-0 items-center justify-between border-b px-4 transition-colors ${headerBg}`}
          >
            {/* Left: identical Audio & Catch the Drop actions as Home feed */}
            <div className="flex items-center gap-1.5">
              <button
                type="button"
                onClick={openShellAudio}
                aria-label="Listen to Top News"
                title="Top News Audio"
                className="flex h-9 w-9 items-center justify-center rounded-full bg-gradient-to-tr from-[#6366F1] via-[#38BDF8] to-[#EC4899] text-white shadow-[0_4px_14px_rgba(99,102,241,0.38)] ring-1 ring-white/30 transition hover:brightness-110 active:scale-95"
              >
                <Headphones className="h-[18px] w-[18px] stroke-[2.2]" />
              </button>

              <button
                type="button"
                onClick={() => setGameOpen(true)}
                aria-label="Play Catch the Drop daily game"
                title="Catch the Drop — Daily Game"
                className="relative flex h-9 w-9 items-center justify-center rounded-full bg-gradient-to-tr from-sky-500 via-cyan-400 to-emerald-400 text-slate-950 shadow-[0_4px_14px_rgba(14,165,233,0.38)] ring-1 ring-white/35 transition hover:brightness-110 active:scale-95"
              >
                <Gamepad2 className="h-[19px] w-[19px] stroke-[2.3]" />
                {gameStreak > 0 && (
                  <span className="absolute -bottom-1 -right-1.5 rounded-full border border-orange-400/80 bg-slate-950 px-1 py-[1px] text-[8.5px] font-extrabold leading-none text-orange-200 shadow">
                    🔥{gameStreak}
                  </span>
                )}
              </button>
            </div>

            <Link
              href="/"
              prefetch
              className={`text-[17px] font-extrabold tracking-tight ${
                isLight ? "text-slate-900" : "text-white"
              }`}
            >
              Daily Drop
            </Link>

            <div className="flex items-center gap-1.5">
              {resolvedIsAdmin && (
                <Link
                  href="/admin"
                  title="Admin Control Center"
                  className={`inline-flex items-center gap-1 rounded-full border px-2 py-1 text-[11px] font-semibold transition ${
                    isLight
                      ? "border-emerald-200 bg-emerald-50 text-emerald-700 hover:bg-emerald-100"
                      : "border-emerald-400/30 bg-emerald-500/15 text-emerald-400 hover:bg-emerald-500/25"
                  }`}
                >
                  <ShieldCheck className="h-3.5 w-3.5" />
                </Link>
              )}

              <Link
                href="/settings"
                prefetch
                aria-label="Settings"
                title="Settings"
                className={`inline-flex h-9 w-9 items-center justify-center rounded-full transition ${
                  isLight
                    ? "text-slate-600 hover:bg-slate-100 hover:text-slate-900"
                    : "text-slate-300 hover:bg-white/[0.06] hover:text-white"
                }`}
              >
                <Settings className="h-[19px] w-[19px] stroke-[1.9]" />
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
            style={{ paddingBottom: "env(safe-area-inset-bottom, 0px)" }}
            className={`fixed bottom-0 left-1/2 z-30 grid min-h-[68px] w-full max-w-[440px] -translate-x-1/2 grid-cols-4 items-center border-t px-2 pt-1.5 transition-colors ${navBg}`}
          >
            <Link
              href="/"
              prefetch
              className="group flex flex-col items-center justify-center gap-1"
            >
              <span
                className={`flex h-7 w-12 items-center justify-center rounded-full transition-colors ${
                  isFeedActive
                    ? isLight
                      ? "bg-indigo-500/12 text-indigo-600"
                      : "bg-cyan-400/15 text-cyan-300"
                    : isLight
                    ? "text-slate-500 group-hover:text-slate-800"
                    : "text-slate-400 group-hover:text-slate-200"
                }`}
              >
                <Newspaper className="h-[19px] w-[19px] stroke-[2]" />
              </span>
              <span
                className={`text-[11px] leading-none transition-colors ${
                  isFeedActive
                    ? isLight
                      ? "font-bold text-indigo-600"
                      : "font-bold text-cyan-300"
                    : isLight
                    ? "font-medium text-slate-500"
                    : "font-medium text-slate-400"
                }`}
              >
                Feed
              </span>
            </Link>

            <Link
              href="/saved"
              prefetch
              className="group flex flex-col items-center justify-center gap-1"
            >
              <span
                className={`relative flex h-7 w-12 items-center justify-center rounded-full transition-colors ${
                  isSavedActive
                    ? isLight
                      ? "bg-indigo-500/12 text-indigo-600"
                      : "bg-cyan-400/15 text-cyan-300"
                    : isLight
                    ? "text-slate-500 group-hover:text-slate-800"
                    : "text-slate-400 group-hover:text-slate-200"
                }`}
              >
                <Bookmark
                  className={`h-[19px] w-[19px] stroke-[2] ${
                    isSavedActive ? "fill-current" : ""
                  }`}
                />
                {savedDrops.length > 0 && !isSavedActive && (
                  <span className="absolute right-2.5 top-1 h-1.5 w-1.5 rounded-full bg-amber-400" />
                )}
              </span>
              <span
                className={`text-[11px] leading-none transition-colors ${
                  isSavedActive
                    ? isLight
                      ? "font-bold text-indigo-600"
                      : "font-bold text-cyan-300"
                    : isLight
                    ? "font-medium text-slate-500"
                    : "font-medium text-slate-400"
                }`}
              >
                Saved
              </span>
            </Link>

            <Link
              href="/submit"
              prefetch
              aria-label="Drop a link"
              className="group flex flex-col items-center justify-center gap-1"
            >
              <span
                className={`flex h-7 w-7 items-center justify-center rounded-full bg-gradient-to-tr from-[#6366F1] via-[#3B82F6] to-[#38BDF8] text-white shadow-[0_4px_14px_rgba(79,70,229,0.35)] transition active:scale-95 ${
                  isDropActive ? "ring-2 ring-indigo-400/50 ring-offset-2 ring-offset-transparent" : ""
                }`}
              >
                <Plus className="h-4 w-4 stroke-[2.8]" />
              </span>
              <span
                className={`text-[11px] leading-none transition-colors ${
                  isDropActive
                    ? isLight
                      ? "font-bold text-indigo-600"
                      : "font-bold text-cyan-300"
                    : isLight
                    ? "font-medium text-slate-500"
                    : "font-medium text-slate-400"
                }`}
              >
                Drop
              </span>
            </Link>

            <Link
              href="/activity"
              prefetch
              className="group flex flex-col items-center justify-center gap-1"
            >
              <span
                className={`flex h-7 w-12 items-center justify-center rounded-full transition-colors ${
                  isActivityActive
                    ? isLight
                      ? "bg-indigo-500/12 text-indigo-600"
                      : "bg-cyan-400/15 text-cyan-300"
                    : isLight
                    ? "text-slate-500 group-hover:text-slate-800"
                    : "text-slate-400 group-hover:text-slate-200"
                }`}
              >
                <Users className="h-[19px] w-[19px] stroke-[2]" />
              </span>
              <span
                className={`text-[11px] leading-none transition-colors ${
                  isActivityActive
                    ? isLight
                      ? "font-bold text-indigo-600"
                      : "font-bold text-cyan-300"
                    : isLight
                    ? "font-medium text-slate-500"
                    : "font-medium text-slate-400"
                }`}
              >
                Activity
              </span>
            </Link>
          </nav>
        )}
        {!hideHeader && (
          <>
            <AudioBriefingPlayer
              drops={drops}
              open={audioOpen}
              mode="top5"
              autoPlaySignal={autoPlaySignal}
              onClose={() => setAudioOpen(false)}
              onJumpToDrop={(dropId) => router.push(`/drop/${dropId}`)}
            />
            <CatchTheDropModal
              open={gameOpen}
              onClose={() => setGameOpen(false)}
              onJumpToDrop={(dropId) => router.push(`/drop/${dropId}`)}
            />
            <SignInPromptDialog
              open={signInPromptOpen}
              onClose={() => setSignInPromptOpen(false)}
              callbackPath={pathname || "/"}
            />
          </>
        )}
      </div>
    </div>
  );
}
