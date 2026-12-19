"use client";

import { useEffect, useState } from "react";
import { Sparkles, X } from "lucide-react";

import { usePreferences } from "@/components/settings/preferences-provider";

export type GuideSectionKey = "saved" | "submit" | "activity" | "settings";

const STORAGE_PREFIX = "dd_guide_dismissed_v1_";
const ALL_KEYS: GuideSectionKey[] = ["saved", "submit", "activity", "settings"];

export function resetAllNavigationGuides(): void {
  try {
    window.localStorage.removeItem("dd_nav_guide_seen_v1");
    for (const key of ALL_KEYS) {
      window.localStorage.removeItem(`${STORAGE_PREFIX}${key}`);
    }
  } catch {
    // Ignore storage errors
  }
}

interface SectionGuideTipProps {
  sectionKey: GuideSectionKey;
  title: string;
  tips: string[];
}

export function SectionGuideTip({
  sectionKey,
  title,
  tips,
}: SectionGuideTipProps) {
  const { preferences } = usePreferences();
  const isLight = preferences.theme === "light";
  const isAmoled = preferences.theme === "amoled";
  const [visible, setVisible] = useState(false);

  useEffect(() => {
    try {
      const dismissed =
        window.localStorage.getItem(`${STORAGE_PREFIX}${sectionKey}`) === "1";
      setVisible(!dismissed);
    } catch {
      setVisible(true);
    }
  }, [sectionKey]);

  const handleDismiss = () => {
    setVisible(false);
    try {
      window.localStorage.setItem(`${STORAGE_PREFIX}${sectionKey}`, "1");
    } catch {
      // Ignore storage errors
    }
  };

  if (!visible) return null;

  return (
    <div
      className={`relative overflow-hidden rounded-2xl border px-3.5 py-3 transition ${
        isLight
          ? "border-slate-200/90 bg-white text-slate-800 shadow-sm"
          : isAmoled
          ? "border-white/10 bg-[#0B0E17] text-slate-100"
          : "border-white/10 bg-[#0F182D]/90 text-slate-100"
      }`}
    >
      <div className="flex items-start justify-between gap-2.5">
        <div className="flex items-start gap-2.5">
          <span
            className={`mt-0.5 flex h-6 w-6 shrink-0 items-center justify-center rounded-full ${
              isLight
                ? "bg-indigo-50 text-indigo-600"
                : "bg-sky-500/15 text-sky-300"
            }`}
          >
            <Sparkles className="h-3.5 w-3.5" />
          </span>
          <div className="min-w-0">
            <p className="text-xs font-bold tracking-tight">{title}</p>
            <p
              className={`mt-0.5 text-[11.5px] leading-relaxed ${
                isLight ? "text-slate-500" : "text-slate-400"
              }`}
            >
              {tips.join(" ")}
            </p>
          </div>
        </div>

        <button
          type="button"
          onClick={handleDismiss}
          aria-label="Dismiss tip"
          className={`flex h-6 w-6 shrink-0 items-center justify-center rounded-full transition ${
            isLight
              ? "text-slate-400 hover:bg-slate-100 hover:text-slate-700"
              : "text-slate-500 hover:bg-white/10 hover:text-slate-200"
          }`}
        >
          <X className="h-3.5 w-3.5" />
        </button>
      </div>
    </div>
  );
}
