"use client";

import { useEffect, useState } from "react";
import Link from "next/link";
import {
  Activity,
  ArrowRight,
  Bookmark,
  Gamepad2,
  Headphones,
  MessageSquare,
  Plus,
  ShieldCheck,
  X,
} from "lucide-react";

import { usePreferences } from "@/components/settings/preferences-provider";

interface NavigationGuideModalProps {
  open: boolean;
  onClose: () => void;
}

const TOTAL_STEPS = 3;

export function NavigationGuideModal({
  open,
  onClose,
}: NavigationGuideModalProps) {
  const { preferences } = usePreferences();
  const isLight = preferences.theme === "light";
  const isAmoled = preferences.theme === "amoled";
  const [step, setStep] = useState(0);

  useEffect(() => {
    if (open) setStep(0);
  }, [open]);

  if (!open) return null;

  const sheetBg = isLight
    ? "border-slate-200/90 bg-white text-slate-900"
    : isAmoled
    ? "border-white/12 bg-black text-slate-100"
    : "border-white/12 bg-[#0B1224] text-slate-100";

  const tileBg = isLight
    ? "border-slate-200/80 bg-slate-50/80"
    : isAmoled
    ? "border-white/10 bg-[#0B0E17]"
    : "border-white/[0.08] bg-white/[0.04]";

  const isLast = step === TOTAL_STEPS - 1;

  return (
    <div
      className="fixed inset-0 z-50 flex items-end justify-center bg-slate-950/60 p-3 backdrop-blur-sm sm:items-center"
      onClick={onClose}
      role="dialog"
      aria-modal="true"
      aria-label="Daily Drop Guide"
    >
      <div
        onClick={(e) => e.stopPropagation()}
        className={`animate-dd-fade-up relative w-full max-w-[400px] overflow-hidden rounded-[28px] border shadow-2xl ${sheetBg}`}
      >
        {/* Subtle brand top glow */}
        {!isAmoled && (
          <div
            aria-hidden
            className="pointer-events-none absolute inset-x-0 top-0 h-28 bg-gradient-to-b from-sky-500/15 via-indigo-500/5 to-transparent"
          />
        )}

        {/* Top bar: Logo + step indicator + Skip */}
        <div className="relative flex items-center justify-between px-5 pt-4">
          <div className="flex items-center gap-2">
            <img
              src="/logo.png"
              alt="Daily Drop"
              className="h-7 w-7 rounded-full border border-white/25 object-cover shadow-sm"
            />
            <span className="text-xs font-extrabold tracking-tight">
              Daily Drop
            </span>
          </div>

          <div className="flex items-center gap-1.5">
            {[0, 1, 2].map((idx) => (
              <button
                key={idx}
                type="button"
                aria-label={`Step ${idx + 1}`}
                onClick={() => setStep(idx)}
                className={`h-1.5 rounded-full transition-all ${
                  step === idx
                    ? isLight
                      ? "w-6 bg-indigo-600"
                      : "w-6 bg-sky-400"
                    : isLight
                    ? "w-1.5 bg-slate-300"
                    : "w-1.5 bg-white/20"
                }`}
              />
            ))}
          </div>

          <button
            type="button"
            onClick={onClose}
            aria-label="Close guide"
            className={`flex h-7 w-7 items-center justify-center rounded-full transition ${
              isLight
                ? "bg-slate-100 text-slate-500 hover:bg-slate-200"
                : "bg-white/10 text-slate-400 hover:bg-white/15"
            }`}
          >
            <X className="h-3.5 w-3.5" />
          </button>
        </div>

        {/* Step Content */}
        <div className="relative px-5 pb-4 pt-5">
          {step === 0 && (
            <div className="space-y-4">
              <div>
                <p
                  className={`text-[11px] font-bold uppercase tracking-wider ${
                    isLight ? "text-indigo-600" : "text-sky-400"
                  }`}
                >
                  Gestures &amp; Feed
                </p>
                <h2 className="mt-1 text-xl font-extrabold tracking-tight">
                  Read &amp; react effortlessly
                </h2>
                <p
                  className={`mt-1 text-xs leading-relaxed ${
                    isLight ? "text-slate-500" : "text-slate-400"
                  }`}
                >
                  Every story is distilled into 3 crisp points. Use quick
                  gestures to shape your feed.
                </p>
              </div>

              <div className="grid grid-cols-2 gap-2.5">
                <div className={`rounded-2xl border p-3.5 ${tileBg}`}>
                  <div className="flex items-center justify-between">
                    <span className="text-2xl leading-none">👍</span>
                    <span
                      className={`rounded-full px-2 py-0.5 text-[10px] font-bold ${
                        isLight
                          ? "bg-indigo-100 text-indigo-700"
                          : "bg-sky-500/20 text-sky-300"
                      }`}
                    >
                      2× Tap
                    </span>
                  </div>
                  <p className="mt-2.5 text-xs font-bold">Double-tap to Like</p>
                  <p
                    className={`mt-0.5 text-[11px] leading-snug ${
                      isLight ? "text-slate-500" : "text-slate-400"
                    }`}
                  >
                    See more stories on this topic.
                  </p>
                </div>

                <div className={`rounded-2xl border p-3.5 ${tileBg}`}>
                  <div className="flex items-center justify-between">
                    <span className="text-2xl leading-none">👎</span>
                    <span
                      className={`rounded-full px-2 py-0.5 text-[10px] font-bold ${
                        isLight
                          ? "bg-rose-100 text-rose-700"
                          : "bg-rose-500/20 text-rose-300"
                      }`}
                    >
                      3× Tap
                    </span>
                  </div>
                  <p className="mt-2.5 text-xs font-bold">
                    Triple-tap to Dislike
                  </p>
                  <p
                    className={`mt-0.5 text-[11px] leading-snug ${
                      isLight ? "text-slate-500" : "text-slate-400"
                    }`}
                  >
                    Private signal — show less like this.
                  </p>
                </div>
              </div>

              <div
                className={`flex items-center gap-3 rounded-2xl border p-3 ${tileBg}`}
              >
                <span
                  className={`flex h-9 w-9 shrink-0 items-center justify-center rounded-xl ${
                    isLight
                      ? "bg-indigo-50 text-indigo-600"
                      : "bg-sky-500/15 text-sky-300"
                  }`}
                >
                  <MessageSquare className="h-4 w-4" />
                </span>
                <div className="min-w-0">
                  <p className="text-xs font-bold">Slide-up Comments</p>
                  <p
                    className={`text-[11px] leading-snug ${
                      isLight ? "text-slate-500" : "text-slate-400"
                    }`}
                  >
                    Tap <strong>Add comment</strong> to like comments &amp;
                    reply without leaving the feed.
                  </p>
                </div>
              </div>
            </div>
          )}

          {step === 1 && (
            <div className="space-y-4">
              <div>
                <p
                  className={`text-[11px] font-bold uppercase tracking-wider ${
                    isLight ? "text-indigo-600" : "text-sky-400"
                  }`}
                >
                  Daily Rituals
                </p>
                <h2 className="mt-1 text-xl font-extrabold tracking-tight">
                  Listen &amp; play in 60 seconds
                </h2>
                <p
                  className={`mt-1 text-xs leading-relaxed ${
                    isLight ? "text-slate-500" : "text-slate-400"
                  }`}
                >
                  Both live right at the top-left of your screen whenever you
                  want a quick break.
                </p>
              </div>

              <div className={`rounded-2xl border p-3.5 ${tileBg}`}>
                <div className="flex items-start gap-3">
                  <span className="flex h-10 w-10 shrink-0 items-center justify-center rounded-full bg-gradient-to-tr from-[#6366F1] via-[#38BDF8] to-[#EC4899] text-white shadow-md">
                    <Headphones className="h-5 w-5" />
                  </span>
                  <div className="min-w-0">
                    <p className="text-xs font-extrabold">
                      Daily Audio Briefing
                    </p>
                    <p
                      className={`mt-0.5 text-[11.5px] leading-relaxed ${
                        isLight ? "text-slate-500" : "text-slate-400"
                      }`}
                    >
                      Stream today&apos;s Top 5 stories hands-free with live
                      synced lyrics, cached locally for instant replay.
                    </p>
                  </div>
                </div>
              </div>

              <div className={`rounded-2xl border p-3.5 ${tileBg}`}>
                <div className="flex items-start gap-3">
                  <span className="flex h-10 w-10 shrink-0 items-center justify-center rounded-full bg-gradient-to-tr from-sky-500 via-cyan-400 to-emerald-400 text-slate-950 shadow-md">
                    <Gamepad2 className="h-5 w-5" />
                  </span>
                  <div className="min-w-0">
                    <p className="text-xs font-extrabold">Catch the Drop</p>
                    <p
                      className={`mt-0.5 text-[11.5px] leading-relaxed ${
                        isLight ? "text-slate-500" : "text-slate-400"
                      }`}
                    >
                      Pull real headlines into the glass and pop fake myths.
                      Earn +5 XP daily, keep your streak alive, and climb the
                      Top 10 leaderboard.
                    </p>
                  </div>
                </div>
              </div>
            </div>
          )}

          {step === 2 && (
            <div className="space-y-4">
              <div>
                <p
                  className={`text-[11px] font-bold uppercase tracking-wider ${
                    isLight ? "text-indigo-600" : "text-sky-400"
                  }`}
                >
                  Your Space
                </p>
                <h2 className="mt-1 text-xl font-extrabold tracking-tight">
                  Save, share &amp; stay private
                </h2>
                <p
                  className={`mt-1 text-xs leading-relaxed ${
                    isLight ? "text-slate-500" : "text-slate-400"
                  }`}
                >
                  Everything stays synced across tabs with zero clutter.
                </p>
              </div>

              <div className="space-y-2">
                {[
                  {
                    icon: Bookmark,
                    title: "Saved Vault",
                    desc: "Bookmark stories for offline reading & quick search.",
                  },
                  {
                    icon: Plus,
                    title: "Drop a Link",
                    desc: "Share any AI or tech link and our AI distills it.",
                  },
                  {
                    icon: Activity,
                    title: "Activity Pulse",
                    desc: "Tap any event to jump straight to that story on Home.",
                  },
                ].map((item) => {
                  const Icon = item.icon;
                  return (
                    <div
                      key={item.title}
                      className={`flex items-center gap-3 rounded-2xl border px-3 py-2.5 ${tileBg}`}
                    >
                      <span
                        className={`flex h-8 w-8 shrink-0 items-center justify-center rounded-xl ${
                          isLight
                            ? "bg-white text-indigo-600 shadow-sm"
                            : "bg-sky-500/15 text-sky-300"
                        }`}
                      >
                        <Icon className="h-4 w-4" />
                      </span>
                      <div className="min-w-0">
                        <p className="text-xs font-bold">{item.title}</p>
                        <p
                          className={`text-[11px] ${
                            isLight ? "text-slate-500" : "text-slate-400"
                          }`}
                        >
                          {item.desc}
                        </p>
                      </div>
                    </div>
                  );
                })}
              </div>

              <div
                className={`flex items-start gap-2.5 rounded-2xl border px-3 py-2.5 ${
                  isLight
                    ? "border-emerald-200/80 bg-emerald-50/70 text-emerald-900"
                    : "border-emerald-400/20 bg-emerald-500/10 text-emerald-100"
                }`}
              >
                <ShieldCheck className="mt-0.5 h-4 w-4 shrink-0 text-emerald-500" />
                <p className="text-[11px] leading-relaxed">
                  Your email &amp; 👎 signals stay private. Zero ads, delete
                  anytime in{" "}
                  <Link
                    href="/privacy"
                    onClick={onClose}
                    className="font-bold underline underline-offset-2"
                  >
                    Privacy Policy
                  </Link>
                  .
                </p>
              </div>
            </div>
          )}
        </div>

        {/* Footer Actions */}
        <div className="flex items-center justify-between gap-2 px-5 pb-5 pt-1">
          {step > 0 ? (
            <button
              type="button"
              onClick={() => setStep((s) => Math.max(0, s - 1))}
              className={`rounded-full px-4 py-2.5 text-xs font-bold transition ${
                isLight
                  ? "text-slate-600 hover:bg-slate-100"
                  : "text-slate-300 hover:bg-white/10"
              }`}
            >
              Back
            </button>
          ) : (
            <button
              type="button"
              onClick={onClose}
              className={`rounded-full px-4 py-2.5 text-xs font-semibold transition ${
                isLight
                  ? "text-slate-400 hover:text-slate-600"
                  : "text-slate-500 hover:text-slate-300"
              }`}
            >
              Skip
            </button>
          )}

          <button
            type="button"
            onClick={() => (isLast ? onClose() : setStep((s) => s + 1))}
            className={`inline-flex items-center gap-1.5 rounded-full px-6 py-2.5 text-xs font-extrabold transition active:scale-95 ${
              isLight
                ? "bg-slate-900 text-white hover:bg-slate-800"
                : "bg-gradient-to-r from-indigo-500 via-sky-400 to-cyan-400 text-slate-950"
            }`}
          >
            <span>{isLast ? "Start Reading" : "Next"}</span>
            {!isLast && <ArrowRight className="h-3.5 w-3.5 stroke-[2.5]" />}
          </button>
        </div>
      </div>
    </div>
  );
}
