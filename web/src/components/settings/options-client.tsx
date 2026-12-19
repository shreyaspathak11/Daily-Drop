"use client";

import { useState } from "react";
import Link from "next/link";
import { useSession } from "next-auth/react";
import {
  ArrowLeft,
  Bell,
  Bookmark,
  Check,
  ChevronRight,
  Compass,
  Flame,
  Gamepad2,
  MessageSquare,
  Moon,
  Share2,
  Shield,
  ShieldCheck,
  Sparkles,
  Sun,
  Trash2,
  User,
} from "lucide-react";

import { InstallAppSettingsRow } from "@/components/pwa/install-app-prompt";
import { NavigationGuideModal } from "@/components/pwa/navigation-guide-modal";
import { resetAllNavigationGuides } from "@/components/pwa/section-guide-tip";
import {
  getStormIdentitySentence,
  StormAvatar,
} from "@/components/pwa/storm-avatar";
import {
  usePreferences,
  type AppTheme,
  type ImageQualityOption,
  type TextSizeOption,
} from "@/components/settings/preferences-provider";
import { useDailyGameQuery } from "@/hooks/use-daily-queries";
import { isAdminEmail } from "@/lib/auth/admin-policy";
import type { ConfiguredOAuthProviders } from "@/lib/auth/options";
import { getPlayerRank } from "@/lib/game-ranks";
import { buildAppShareText } from "@/lib/share-copy";

interface OptionsClientProps {
  configuredProviders?: ConfiguredOAuthProviders;
}

const AUDIO_SPEEDS = [1, 1.25, 1.5, 1.75] as const;

function SectionLabel({ label, isLight }: { label: string; isLight: boolean }) {
  return (
    <p
      className={`mb-2 pl-1 text-[10.5px] font-bold uppercase tracking-[0.08em] ${
        isLight ? "text-slate-400" : "text-slate-500"
      }`}
    >
      {label}
    </p>
  );
}

function ChoiceChipButton({
  label,
  selected,
  isLight,
  isAmoled,
  icon,
  onClick,
}: {
  label: string;
  selected: boolean;
  isLight: boolean;
  isAmoled: boolean;
  icon?: React.ReactNode;
  onClick: () => void;
}) {
  return (
    <button
      type="button"
      onClick={onClick}
      className={`flex flex-1 items-center justify-center gap-1.5 rounded-[13px] border py-2.5 text-xs transition-all active:scale-[0.98] ${
        selected
          ? isLight
            ? "border-transparent bg-[#0F172A] font-bold text-white shadow-sm"
            : "border-transparent bg-sky-500 font-bold text-white shadow-sm"
          : isLight
          ? "border-slate-200 bg-[#F8FAFC] font-medium text-slate-600 hover:border-slate-300"
          : isAmoled
          ? "border-white/10 bg-black font-medium text-slate-300 hover:border-white/20"
          : "border-white/10 bg-[#0B1120] font-medium text-slate-300 hover:border-white/20"
      }`}
    >
      {icon}
      <span>{label}</span>
    </button>
  );
}

export function OptionsClient(_props: OptionsClientProps) {
  const { data: session } = useSession();
  const { preferences, updatePreferences } = usePreferences();
  const { data: gameData } = useDailyGameQuery(true);
  const [sharedCopied, setSharedCopied] = useState(false);

  const playerTotalXp = gameData?.stats.totalXp ?? 0;
  const playerStreak = gameData?.stats.streak ?? 0;
  const stormRank = getPlayerRank(playerTotalXp);
  const stormMessage = getStormIdentitySentence({
    current: stormRank.current,
    next: stormRank.next,
    totalXp: playerTotalXp,
    xpToNext: stormRank.xpToNext,
  });
  const [guideOpen, setGuideOpen] = useState(false);
  const [pushStatus, setPushStatus] = useState<string | null>(null);
  const [subscribingPush, setSubscribingPush] = useState(false);

  const sessionEmail = session?.user?.email?.toLowerCase() ?? null;
  const profile = sessionEmail
    ? {
        email: sessionEmail,
        display_name: session?.user?.name || sessionEmail.split("@")[0],
        avatar_url: session?.user?.image ?? null,
      }
    : null;
  const isAdmin = Boolean(sessionEmail && isAdminEmail(sessionEmail));

  const isLight = preferences.theme === "light";
  const isAmoled = preferences.theme === "amoled";

  const pageBg = isLight
    ? "bg-[#F8FAFC] text-slate-900"
    : isAmoled
    ? "bg-black text-slate-100"
    : "bg-[#0B1120] text-slate-100";

  const cardBg = isLight
    ? "border-slate-200/90 bg-white"
    : isAmoled
    ? "border-white/10 bg-[#0B0B0C]"
    : "border-white/[0.08] bg-[#111A2E]";

  const dividerColor = isLight ? "border-slate-200/80" : "border-white/[0.08]";
  const subTextColor = isLight ? "text-slate-500" : "text-slate-400";
  const accentText = isLight ? "text-blue-600" : "text-sky-400";

  const urlBase64ToUint8Array = (base64String: string): Uint8Array => {
    const padding = "=".repeat((4 - (base64String.length % 4)) % 4);
    const base64 = (base64String + padding)
      .replace(/-/g, "+")
      .replace(/_/g, "/");
    const rawData = window.atob(base64);
    const outputArray = new Uint8Array(rawData.length);
    for (let i = 0; i < rawData.length; i += 1) {
      outputArray[i] = rawData.charCodeAt(i);
    }
    return outputArray;
  };

  const handleToggleNotifications = async () => {
    const next = !preferences.notificationsEnabled;
    setPushStatus(null);

    if (!next) {
      updatePreferences({ notificationsEnabled: false });
      return;
    }

    if (typeof window === "undefined" || !("Notification" in window)) {
      setPushStatus("Notifications are not supported in this browser.");
      return;
    }

    setSubscribingPush(true);
    try {
      const permission = await Notification.requestPermission();
      if (permission !== "granted") {
        setPushStatus("Notification permission was denied.");
        return;
      }

      const vapidKey = process.env.NEXT_PUBLIC_VAPID_PUBLIC_KEY || "";
      if (
        "serviceWorker" in navigator &&
        "PushManager" in window &&
        vapidKey &&
        !vapidKey.includes("your-vapid")
      ) {
        const registration = await navigator.serviceWorker.ready;
        const subscription = await registration.pushManager.subscribe({
          userVisibleOnly: true,
          applicationServerKey: urlBase64ToUint8Array(vapidKey) as BufferSource,
        });
        const response = await fetch("/api/push/subscribe", {
          method: "POST",
          headers: { "Content-Type": "application/json" },
          body: JSON.stringify(subscription.toJSON()),
        });
        if (!response.ok) {
          setPushStatus("Could not register push alerts. Try again.");
          return;
        }
      }

      updatePreferences({ notificationsEnabled: true });
      setPushStatus("Drop Alerts enabled!");
    } catch {
      setPushStatus("Could not enable Drop Alerts right now.");
    } finally {
      setSubscribingPush(false);
    }
  };

  const handleShareApp = async () => {
    const shareUrl = window.location.origin;
    try {
      if (navigator.share) {
        await navigator.share({
          title: "Daily Drop — 60-second AI & Tech Shorts",
          text: buildAppShareText(shareUrl, false),
          url: shareUrl,
        });
      } else {
        await navigator.clipboard.writeText(buildAppShareText(shareUrl, true));
        setSharedCopied(true);
        setTimeout(() => setSharedCopied(false), 2000);
      }
    } catch {
      // Share dismissed
    }
  };

  const previewTextSize =
    preferences.textSize === "small"
      ? "text-[12px]"
      : preferences.textSize === "large"
      ? "text-[15.5px]"
      : "text-[13.5px]";

  return (
    <div className={`flex min-h-dvh flex-col ${pageBg}`}>
      {/* Instant Header matching mobile OptionsScreen */}
      <header
        className={`sticky top-0 z-20 flex h-14 items-center gap-2 px-3 backdrop-blur-md ${
          isLight
            ? "bg-[#F8FAFC]/95"
            : isAmoled
            ? "bg-black/95"
            : "bg-[#0B1120]/95"
        }`}
      >
        <Link
          href="/"
          aria-label="Back to feed"
          className={`inline-flex h-10 w-10 items-center justify-center rounded-full transition ${
            isLight
              ? "text-slate-900 hover:bg-slate-200/70"
              : "text-white hover:bg-white/10"
          }`}
        >
          <ArrowLeft className="h-5 w-5" />
        </Link>
        <h1 className="text-[19px] font-bold tracking-tight">Options</h1>
      </header>

      <div className="flex-1 space-y-5 px-[18px] pb-10 pt-2">
        {/* ACCOUNT CARD */}
        <section>
          <SectionLabel label="ACCOUNT" isLight={isLight} />
          <div
            className={`flex items-center gap-3 rounded-[20px] border p-3.5 ${cardBg}`}
          >
            {profile?.avatar_url ? (
              <img
                src={profile.avatar_url}
                alt={profile.display_name}
                className="h-10 w-10 shrink-0 rounded-full object-cover"
              />
            ) : (
              <div
                className={`flex h-10 w-10 shrink-0 items-center justify-center rounded-full ${
                  isLight
                    ? "bg-blue-50 text-blue-600"
                    : "bg-sky-500/15 text-sky-400"
                }`}
              >
                <User className="h-[18px] w-[18px]" />
              </div>
            )}

            <div className="min-w-0 flex-1">
              <p className="truncate text-[14.5px] font-bold leading-snug">
                {profile ? profile.display_name : "Guest Mode"}
              </p>
              <p className={`truncate text-xs ${subTextColor}`}>
                {profile ? profile.email : "Not signed in"}
              </p>
            </div>

            <div className="flex shrink-0 items-center gap-2">
              {isAdmin && (
                <Link
                  href="/admin"
                  className={`inline-flex items-center gap-1 rounded-full border px-2.5 py-1 text-[11px] font-bold ${
                    isLight
                      ? "border-emerald-200 bg-emerald-50 text-emerald-700"
                      : "border-emerald-400/30 bg-emerald-500/15 text-emerald-400"
                  }`}
                >
                  <ShieldCheck className="h-3.5 w-3.5" />
                  Admin
                </Link>
              )}
              <Link
                href="/login"
                className={`px-2 py-1 text-[13.5px] font-bold transition hover:opacity-80 ${accentText}`}
              >
                {profile ? "Manage" : "Sign In"}
              </Link>
            </div>
          </div>
        </section>

        {/* STORM RANK AVATAR PROFILE CARD */}
        <section>
          <SectionLabel label="STORM RANK" isLight={isLight} />
          <div className={`rounded-[22px] border p-4 ${cardBg}`}>
            <div className="flex items-center gap-3.5">
              <StormAvatar rankId={stormRank.current.id} size={68} animate showAura />
              <div className="min-w-0 flex-1">
                <div className="flex flex-wrap items-center gap-1.5">
                  <span className="text-[15px] font-extrabold tracking-tight">
                    {stormRank.current.name}
                  </span>
                  <span
                    className={`rounded-full px-2 py-0.5 font-mono text-[10.5px] font-bold ${
                      isLight
                        ? "bg-sky-50 text-sky-700"
                        : "bg-cyan-500/15 text-cyan-300"
                    }`}
                  >
                    {playerTotalXp} XP
                  </span>
                  {playerStreak > 0 && (
                    <span
                      className={`inline-flex items-center gap-0.5 rounded-full px-2 py-0.5 font-mono text-[10.5px] font-bold ${
                        isLight
                          ? "bg-amber-50 text-amber-700"
                          : "bg-amber-500/15 text-amber-300"
                      }`}
                    >
                      <Flame className="h-3 w-3 fill-amber-400 text-amber-500" />
                      {playerStreak}d
                    </span>
                  )}
                </div>
                <p className={`mt-1 text-xs leading-relaxed ${subTextColor}`}>
                  {stormMessage}
                </p>
              </div>
            </div>

            <div className="mt-3.5">
              <div className="flex items-center justify-between text-[10.5px] font-semibold">
                <span className={subTextColor}>
                  {stormRank.current.emoji} {stormRank.current.name}
                </span>
                <span className={accentText}>
                  {stormRank.next
                    ? `${stormRank.xpToNext} XP to ${stormRank.next.name}`
                    : "🌀 Apex Storm Unlocked"}
                </span>
              </div>
              <div
                className={`mt-1.5 h-2 w-full overflow-hidden rounded-full ${
                  isLight ? "bg-slate-200" : "bg-white/10"
                }`}
              >
                <div
                  className="h-full rounded-full bg-gradient-to-r from-sky-500 via-cyan-400 to-indigo-400 transition-all duration-700"
                  style={{ width: `${stormRank.progressPct}%` }}
                />
              </div>
            </div>

            <Link
              href="/game"
              className={`mt-3.5 flex w-full items-center justify-center gap-2 rounded-2xl border py-2.5 text-xs font-extrabold transition active:scale-[0.98] ${
                isLight
                  ? "border-sky-200 bg-sky-50 text-sky-700 hover:bg-sky-100"
                  : "border-cyan-400/30 bg-cyan-500/15 text-cyan-200 hover:bg-cyan-500/25"
              }`}
            >
              <Gamepad2 className="h-4 w-4" />
              <span>Play Catch the Drop to Earn XP</span>
            </Link>
          </div>
        </section>

        {/* APPEARANCE */}
        <section>
          <SectionLabel label="APPEARANCE" isLight={isLight} />
          <div className={`rounded-[20px] border p-3.5 ${cardBg}`}>
            <div className="flex items-center gap-2">
              <ChoiceChipButton
                label="Light"
                icon={<Sun className="h-3.5 w-3.5" />}
                selected={preferences.theme === "light"}
                isLight={isLight}
                isAmoled={isAmoled}
                onClick={() => updatePreferences({ theme: "light" as AppTheme })}
              />
              <ChoiceChipButton
                label="Dark"
                icon={<Moon className="h-3.5 w-3.5" />}
                selected={preferences.theme === "dark"}
                isLight={isLight}
                isAmoled={isAmoled}
                onClick={() => updatePreferences({ theme: "dark" as AppTheme })}
              />
              <ChoiceChipButton
                label="AMOLED"
                icon={<Sparkles className="h-3.5 w-3.5" />}
                selected={preferences.theme === "amoled"}
                isLight={isLight}
                isAmoled={isAmoled}
                onClick={() => updatePreferences({ theme: "amoled" as AppTheme })}
              />
            </div>
          </div>
        </section>

        {/* READING TEXT SIZE */}
        <section>
          <SectionLabel label="READING TEXT SIZE" isLight={isLight} />
          <div className={`space-y-3 rounded-[20px] border p-3.5 ${cardBg}`}>
            <div className="flex items-center gap-2">
              <ChoiceChipButton
                label="Small"
                selected={preferences.textSize === "small"}
                isLight={isLight}
                isAmoled={isAmoled}
                onClick={() =>
                  updatePreferences({ textSize: "small" as TextSizeOption })
                }
              />
              <ChoiceChipButton
                label="Medium"
                selected={preferences.textSize === "medium"}
                isLight={isLight}
                isAmoled={isAmoled}
                onClick={() =>
                  updatePreferences({ textSize: "medium" as TextSizeOption })
                }
              />
              <ChoiceChipButton
                label="Large"
                selected={preferences.textSize === "large"}
                isLight={isLight}
                isAmoled={isAmoled}
                onClick={() =>
                  updatePreferences({ textSize: "large" as TextSizeOption })
                }
              />
            </div>

            <div
              className={`rounded-[14px] border px-3 py-3 leading-relaxed ${
                isLight
                  ? "border-slate-200 bg-[#F8FAFC] text-slate-600"
                  : isAmoled
                  ? "border-white/10 bg-black text-slate-300"
                  : "border-white/[0.08] bg-[#0B1120] text-slate-300"
              } ${previewTextSize}`}
            >
              Sample summary text size.
            </div>
          </div>
        </section>

        {/* IMAGE QUALITY & DATA SAVER */}
        <section>
          <SectionLabel label="IMAGE QUALITY & DATA SAVER" isLight={isLight} />
          <div className={`rounded-[20px] border p-3.5 ${cardBg}`}>
            <div className="flex items-center gap-2">
              <ChoiceChipButton
                label="HD"
                selected={preferences.imageQuality === "hd"}
                isLight={isLight}
                isAmoled={isAmoled}
                onClick={() =>
                  updatePreferences({ imageQuality: "hd" as ImageQualityOption })
                }
              />
              <ChoiceChipButton
                label="Standard"
                selected={preferences.imageQuality === "standard"}
                isLight={isLight}
                isAmoled={isAmoled}
                onClick={() =>
                  updatePreferences({
                    imageQuality: "standard" as ImageQualityOption,
                  })
                }
              />
              <ChoiceChipButton
                label="Text Only"
                selected={preferences.imageQuality === "text-only"}
                isLight={isLight}
                isAmoled={isAmoled}
                onClick={() =>
                  updatePreferences({
                    imageQuality: "text-only" as ImageQualityOption,
                  })
                }
              />
            </div>
          </div>
        </section>

        {/* AUDIO BRIEFING SPEED */}
        <section>
          <SectionLabel label="AUDIO BRIEFING SPEED" isLight={isLight} />
          <div className={`rounded-[20px] border p-3.5 ${cardBg}`}>
            <div className="flex items-center gap-2">
              {AUDIO_SPEEDS.map((speed) => (
                <ChoiceChipButton
                  key={speed}
                  label={`${speed}x`}
                  selected={Math.abs(preferences.audioSpeed - speed) < 0.01}
                  isLight={isLight}
                  isAmoled={isAmoled}
                  onClick={() => updatePreferences({ audioSpeed: speed })}
                />
              ))}
            </div>
          </div>
        </section>

        {/* NOTIFICATIONS */}
        <section>
          <SectionLabel label="NOTIFICATIONS" isLight={isLight} />
          <div
            className={`flex items-center justify-between rounded-[20px] border px-4 py-3.5 ${cardBg}`}
          >
            <div className="flex items-center gap-3.5">
              <Bell className={`h-[18px] w-[18px] ${subTextColor}`} />
              <div>
                <span className="block text-sm font-semibold">Drop Alerts</span>
                <span className={`block text-[11px] ${subTextColor}`}>
                  Get notified when new tech stories drop
                </span>
              </div>
            </div>

            <button
              type="button"
              role="switch"
              disabled={subscribingPush}
              aria-checked={preferences.notificationsEnabled}
              aria-label="Enable Drop Alerts"
              onClick={() => void handleToggleNotifications()}
              className={`relative h-6 w-11 rounded-full transition-colors disabled:opacity-50 ${
                preferences.notificationsEnabled
                  ? isLight
                    ? "bg-blue-600"
                    : "bg-sky-500"
                  : isLight
                  ? "bg-slate-300"
                  : "bg-slate-700"
              }`}
            >
              <span
                className={`absolute top-0.5 h-5 w-5 rounded-full bg-white shadow transition-transform ${
                  preferences.notificationsEnabled ? "left-5" : "left-0.5"
                }`}
              />
            </button>
          </div>
          {pushStatus && (
            <p
              className={`mt-2 rounded-xl border px-3 py-1.5 text-[11px] font-medium ${
                isLight
                  ? "border-blue-200 bg-blue-50 text-blue-700"
                  : "border-cyan-400/20 bg-cyan-500/10 text-cyan-200"
              }`}
            >
              {pushStatus}
            </p>
          )}
        </section>

        {/* APP & COMMUNITY */}
        <section>
          <SectionLabel label="APP & COMMUNITY" isLight={isLight} />
          <div className={`overflow-hidden rounded-[20px] border ${cardBg}`}>
            <InstallAppSettingsRow isLight={isLight} subTextColor={subTextColor} />

            <Link
              href="/saved"
              className={`flex items-center justify-between border-b px-4 py-3.5 transition ${dividerColor} ${
                isLight ? "hover:bg-slate-50" : "hover:bg-white/[0.03]"
              }`}
            >
              <span className="flex items-center gap-3.5 text-sm font-semibold">
                <Bookmark className={`h-[18px] w-[18px] ${subTextColor}`} />
                Saved Stories
              </span>
              <ChevronRight className={`h-4 w-4 ${subTextColor}`} />
            </Link>

            <Link
              href="/onboarding"
              className={`flex items-center justify-between border-b px-4 py-3.5 transition ${dividerColor} ${
                isLight ? "hover:bg-slate-50" : "hover:bg-white/[0.03]"
              }`}
            >
              <span className="flex items-center gap-3.5 text-sm font-semibold">
                <Sparkles className={`h-[18px] w-[18px] ${subTextColor}`} />
                Replay Onboarding Tour
              </span>
              <ChevronRight className={`h-4 w-4 ${subTextColor}`} />
            </Link>

            <button
              type="button"
              onClick={() => void handleShareApp()}
              className={`flex w-full items-center justify-between border-b px-4 py-3.5 text-left transition ${dividerColor} ${
                isLight ? "hover:bg-slate-50" : "hover:bg-white/[0.03]"
              }`}
            >
              <span className="flex items-center gap-3.5 text-sm font-semibold">
                <Share2 className={`h-[18px] w-[18px] ${subTextColor}`} />
                Share Daily Drop
              </span>
              {sharedCopied ? (
                <span className="inline-flex items-center gap-1 text-xs font-semibold text-emerald-500">
                  <Check className="h-3.5 w-3.5" />
                  Copied
                </span>
              ) : (
                <ChevronRight className={`h-4 w-4 ${subTextColor}`} />
              )}
            </button>

            <button
              type="button"
              onClick={() => {
                resetAllNavigationGuides();
                setGuideOpen(true);
              }}
              className={`flex w-full items-center justify-between border-b px-4 py-3.5 text-left transition ${dividerColor} ${
                isLight ? "hover:bg-slate-50" : "hover:bg-white/[0.03]"
              }`}
            >
              <span className="flex items-center gap-3.5 text-sm font-semibold">
                <Compass className={`h-[18px] w-[18px] ${subTextColor}`} />
                Navigation Guide &amp; Section Tips
              </span>
              <ChevronRight className={`h-4 w-4 ${subTextColor}`} />
            </button>

            <Link
              href="/feedback"
              className={`flex items-center justify-between px-4 py-3.5 transition ${
                isLight ? "hover:bg-slate-50" : "hover:bg-white/[0.03]"
              }`}
            >
              <span className="flex items-center gap-3.5 text-sm font-semibold">
                <MessageSquare className={`h-[18px] w-[18px] ${subTextColor}`} />
                Send Feedback
              </span>
              <ChevronRight className={`h-4 w-4 ${subTextColor}`} />
            </Link>
          </div>
        </section>

        {/* PRIVACY & LEGAL */}
        <section>
          <SectionLabel label="PRIVACY & LEGAL" isLight={isLight} />
          <div className={`overflow-hidden rounded-[20px] border ${cardBg}`}>
            <Link
              href="/privacy"
              className={`flex items-center justify-between border-b px-4 py-3.5 transition ${dividerColor} ${
                isLight ? "hover:bg-slate-50" : "hover:bg-white/[0.03]"
              }`}
            >
              <span className="flex items-center gap-3.5 text-sm font-semibold">
                <Shield className={`h-[18px] w-[18px] ${subTextColor}`} />
                Privacy Policy
              </span>
              <ChevronRight className={`h-4 w-4 ${subTextColor}`} />
            </Link>

            <Link
              href="/delete-account"
              className={`flex items-center justify-between px-4 py-3.5 transition ${
                isLight ? "hover:bg-rose-50/70" : "hover:bg-rose-500/10"
              }`}
            >
              <span className="flex items-center gap-3.5 text-sm font-semibold text-rose-500">
                <Trash2 className="h-[18px] w-[18px]" />
                Delete Account
              </span>
              <ChevronRight className="h-4 w-4 text-rose-400" />
            </Link>
          </div>
        </section>

        {/* CREATOR FOOTER WITH CLICKABLE LINKEDIN */}
        <footer className="pt-3 text-center">
          <p className={`text-[12.5px] ${subTextColor}`}>
            Made with ❤️ by{" "}
            <a
              href="https://www.linkedin.com/in/shreyas-pathak-11s/"
              target="_blank"
              rel="noopener noreferrer"
              className={`font-bold underline underline-offset-2 ${accentText}`}
            >
              Shreyas Pathak
            </a>{" "}
            for tech enthusiasts
          </p>
        </footer>
      </div>

      <NavigationGuideModal
        open={guideOpen}
        onClose={() => setGuideOpen(false)}
      />
    </div>
  );
}
