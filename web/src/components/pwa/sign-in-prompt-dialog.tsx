"use client";

import Link from "next/link";
import { ArrowRight, Headphones, X } from "lucide-react";

import { usePreferences } from "@/components/settings/preferences-provider";

interface SignInPromptDialogProps {
  open: boolean;
  onClose: () => void;
  title?: string;
  message?: string;
  callbackPath?: string;
}

export function SignInPromptDialog({
  open,
  onClose,
  title = "Sign in to listen",
  message = "To use Audio Briefing, please sign in.",
  callbackPath = "/",
}: SignInPromptDialogProps) {
  const { preferences } = usePreferences();
  const isLight = preferences.theme === "light";
  const isAmoled = preferences.theme === "amoled";

  if (!open) return null;

  return (
    <div
      role="dialog"
      aria-modal="true"
      aria-labelledby="signin-prompt-title"
      onClick={onClose}
      className={`fixed inset-0 z-50 flex items-center justify-center px-6 backdrop-blur-sm ${
        isLight ? "bg-slate-900/40" : "bg-black/70"
      }`}
    >
      <div
        onClick={(e) => e.stopPropagation()}
        className={`animate-dd-fade-up relative w-full max-w-[330px] rounded-[26px] border p-6 text-center shadow-2xl ${
          isLight
            ? "border-slate-200 bg-white text-slate-900"
            : isAmoled
            ? "border-white/12 bg-[#0B0B0C] text-white"
            : "border-white/10 bg-[#111A2E] text-white"
        }`}
      >
        <button
          type="button"
          onClick={onClose}
          aria-label="Close dialog"
          className={`absolute right-3.5 top-3.5 flex h-8 w-8 items-center justify-center rounded-full transition ${
            isLight
              ? "text-slate-400 hover:bg-slate-100 hover:text-slate-700"
              : "text-slate-400 hover:bg-white/10 hover:text-white"
          }`}
        >
          <X className="h-4 w-4" />
        </button>

        <div className="mx-auto flex h-14 w-14 items-center justify-center rounded-full bg-gradient-to-tr from-[#6366F1] via-[#38BDF8] to-[#EC4899] text-white shadow-[0_8px_24px_rgba(99,102,241,0.38)]">
          <Headphones className="h-6 w-6 stroke-[2.2]" />
        </div>

        <h2
          id="signin-prompt-title"
          className="mt-4 text-[18px] font-extrabold tracking-tight"
        >
          {title}
        </h2>

        <p
          className={`mt-1.5 text-xs leading-relaxed ${
            isLight ? "text-slate-500" : "text-slate-400"
          }`}
        >
          {message}
        </p>

        <div className="mt-5 flex flex-col gap-2">
          <Link
            href={`/login?next=${encodeURIComponent(callbackPath)}`}
            onClick={onClose}
            className="inline-flex w-full items-center justify-center gap-2 rounded-full bg-gradient-to-r from-[#6366F1] via-[#4F46E5] to-[#3B82F6] py-3 text-sm font-bold text-white shadow-[0_8px_22px_rgba(79,70,229,0.3)] transition hover:brightness-105 active:scale-[0.98]"
          >
            <span>Sign In</span>
            <ArrowRight className="h-4 w-4 stroke-[2.4]" />
          </Link>

          <button
            type="button"
            onClick={onClose}
            className={`w-full rounded-full py-2.5 text-xs font-semibold transition ${
              isLight
                ? "text-slate-500 hover:bg-slate-100 hover:text-slate-800"
                : "text-slate-400 hover:bg-white/[0.06] hover:text-white"
            }`}
          >
            Not now
          </button>
        </div>
      </div>
    </div>
  );
}
