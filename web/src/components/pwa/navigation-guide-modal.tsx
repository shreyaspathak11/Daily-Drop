"use client";

import Link from "next/link";
import {
  Activity,
  Bookmark,
  Compass,
  Gamepad2,
  PlusCircle,
  ShieldCheck,
  Smartphone,
  X,
} from "lucide-react";

import { usePreferences } from "@/components/settings/preferences-provider";

interface NavigationGuideModalProps {
  open: boolean;
  onClose: () => void;
}

const GUIDE_SECTIONS = [
  {
    icon: Smartphone,
    title: "Shorts Feed",
    detail:
      "Swipe up/down for 60-second AI & tech stories. Tap 🔊 to listen, 🔖 to save offline, 👍 💡 ⚡ 👎 to tune your feed, 💬 for Squad Chat, and Read ↗ for the original source.",
  },
  {
    icon: Gamepad2,
    title: "Catch the Drop (Daily Game)",
    detail:
      "Tap the arcade gamepad icon at the top-left to play today's 60-second Fact vs. Myth game (+5 XP/day, +1 XP perfect bonus), build your streak, compete in the Top 10 leaderboard, and rank up from Dewdrop → Rainmaker → Hailstorm → Cloudburst → Hurricane.",
  },
  {
    icon: Bookmark,
    title: "Saved Vault",
    detail:
      "All stories you bookmark live here for offline reading, search, source filtering, and quick audio playback.",
  },
  {
    icon: PlusCircle,
    title: "Share a Link (+)",
    detail:
      "Found a great tech/AI article? Paste the link, add an optional note, and our AI summarizes it for the community.",
  },
  {
    icon: Activity,
    title: "Community Activity",
    detail:
      "Follow live reactions and Squad Chat discussions, and toggle daily Drop Alerts.",
  },
] as const;

export function NavigationGuideModal({
  open,
  onClose,
}: NavigationGuideModalProps) {
  const { preferences } = usePreferences();
  const isLight = preferences.theme === "light";
  const isAmoled = preferences.theme === "amoled";

  if (!open) return null;

  return (
    <div
      className="fixed inset-0 z-50 flex items-end justify-center bg-slate-950/65 p-3 backdrop-blur-sm sm:items-center"
      onClick={onClose}
      role="dialog"
      aria-modal="true"
      aria-label="Daily Drop Navigation Guide"
    >
      <div
        onClick={(e) => e.stopPropagation()}
        className={`w-full max-w-md overflow-hidden rounded-[26px] border shadow-2xl ${
          isLight
            ? "border-slate-200 bg-white text-slate-900"
            : isAmoled
            ? "border-white/15 bg-black text-slate-100"
            : "border-white/15 bg-[#0F172A] text-slate-100"
        }`}
      >
        <div
          className={`flex items-center justify-between border-b px-5 py-4 ${
            isLight ? "border-slate-100" : "border-white/[0.08]"
          }`}
        >
          <div className="flex items-center gap-2.5">
            <span
              className={`flex h-9 w-9 items-center justify-center rounded-xl ${
                isLight
                  ? "bg-indigo-50 text-indigo-600"
                  : "bg-cyan-500/15 text-cyan-300"
              }`}
            >
              <Compass className="h-5 w-5" />
            </span>
            <div>
              <h2 className="text-base font-extrabold tracking-tight">
                Quick Navigation Guide
              </h2>
              <p
                className={`text-[11px] ${
                  isLight ? "text-slate-500" : "text-slate-400"
                }`}
              >
                How each section of Daily Drop works
              </p>
            </div>
          </div>

          <button
            type="button"
            onClick={onClose}
            aria-label="Close guide"
            className={`flex h-8 w-8 items-center justify-center rounded-full border transition ${
              isLight
                ? "border-slate-200 text-slate-500 hover:bg-slate-100"
                : "border-white/10 text-slate-400 hover:bg-white/10"
            }`}
          >
            <X className="h-4 w-4" />
          </button>
        </div>

        <div className="max-h-[68dvh] space-y-2.5 overflow-y-auto px-5 py-4">
          {GUIDE_SECTIONS.map((item) => {
            const Icon = item.icon;
            return (
              <div
                key={item.title}
                className={`flex items-start gap-3 rounded-2xl border p-3 ${
                  isLight
                    ? "border-slate-200/80 bg-slate-50/70"
                    : "border-white/[0.08] bg-white/[0.03]"
                }`}
              >
                <span
                  className={`mt-0.5 flex h-8 w-8 shrink-0 items-center justify-center rounded-xl ${
                    isLight
                      ? "bg-white text-indigo-600 shadow-sm"
                      : "bg-cyan-500/15 text-cyan-300"
                  }`}
                >
                  <Icon className="h-4 w-4" />
                </span>
                <div className="min-w-0">
                  <h3 className="text-xs font-bold">{item.title}</h3>
                  <p
                    className={`mt-0.5 text-[11.5px] leading-relaxed ${
                      isLight ? "text-slate-600" : "text-slate-300"
                    }`}
                  >
                    {item.detail}
                  </p>
                </div>
              </div>
            );
          })}

          {/* Reaction Emoji Legend so new users immediately understand each signal */}
          <div
            className={`rounded-2xl border p-3 ${
              isLight
                ? "border-indigo-200/80 bg-indigo-50/50"
                : "border-cyan-400/20 bg-cyan-500/10"
            }`}
          >
            <h3 className="text-xs font-bold">What the Reaction Emojis Mean</h3>
            <div className="mt-2 grid grid-cols-2 gap-2">
              {[
                { emoji: "👍", label: "Useful", desc: "Show more like this" },
                { emoji: "💡", label: "Insightful", desc: "Deep / learned something" },
                { emoji: "⚡", label: "Breaking", desc: "Must-know tech news" },
                { emoji: "👎", label: "Not for me", desc: "Private — show less" },
              ].map((item) => (
                <div
                  key={item.emoji}
                  className={`flex items-start gap-2 rounded-xl border p-2 ${
                    isLight
                      ? "border-slate-200/80 bg-white"
                      : "border-white/10 bg-[#0B1224]/80"
                  }`}
                >
                  <span className="text-base leading-none">{item.emoji}</span>
                  <div className="min-w-0">
                    <p className="text-[11px] font-bold leading-tight">
                      {item.label}
                    </p>
                    <p
                      className={`mt-0.5 text-[10px] leading-snug ${
                        isLight ? "text-slate-500" : "text-slate-400"
                      }`}
                    >
                      {item.desc}
                    </p>
                  </div>
                </div>
              ))}
            </div>
          </div>

          {/* Built-in Privacy Assurance */}
          <div
            className={`flex items-start gap-3 rounded-2xl border p-3 ${
              isLight
                ? "border-emerald-200 bg-emerald-50/70"
                : "border-emerald-400/25 bg-emerald-500/10"
            }`}
          >
            <span
              className={`mt-0.5 flex h-8 w-8 shrink-0 items-center justify-center rounded-xl ${
                isLight
                  ? "bg-white text-emerald-600 shadow-sm"
                  : "bg-emerald-500/20 text-emerald-300"
              }`}
            >
              <ShieldCheck className="h-4 w-4" />
            </span>
            <div className="min-w-0">
              <h3 className="text-xs font-bold">Your Privacy Is Protected</h3>
              <p
                className={`mt-0.5 text-[11.5px] leading-relaxed ${
                  isLight ? "text-emerald-900/80" : "text-emerald-100/85"
                }`}
              >
                Only your display name appears on chats/submissions — your email
                and 👎 feedback are never visible to other users. Zero ads, zero
                data selling, and 1-tap account deletion anytime in{" "}
                <Link
                  href="/privacy"
                  onClick={onClose}
                  className="font-semibold underline underline-offset-2"
                >
                  Privacy Policy
                </Link>
                .
              </p>
            </div>
          </div>
        </div>

        <div
          className={`border-t px-5 py-3.5 ${
            isLight ? "border-slate-100" : "border-white/[0.08]"
          }`}
        >
          <button
            type="button"
            onClick={onClose}
            className={`w-full rounded-full py-2.5 text-xs font-bold transition active:scale-[0.99] ${
              isLight
                ? "bg-slate-900 text-white hover:bg-slate-800"
                : "bg-gradient-to-r from-indigo-500 via-sky-400 to-cyan-400 text-slate-950"
            }`}
          >
            Got it — Start Reading
          </button>
        </div>
      </div>
    </div>
  );
}
