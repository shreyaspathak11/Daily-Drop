"use client";

import { useEffect, useState } from "react";
import { Compass, X } from "lucide-react";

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
      className={`rounded-2xl border p-3.5 transition ${
        isLight
          ? "border-indigo-200/80 bg-indigo-50/70 text-slate-800"
          : "border-cyan-400/25 bg-cyan-500/10 text-slate-100"
      }`}
    >
      <div className="flex items-start justify-between gap-2.5">
        <div className="flex items-start gap-2.5">
          <span
            className={`mt-0.5 flex h-7 w-7 shrink-0 items-center justify-center rounded-xl ${
              isLight
                ? "bg-indigo-100 text-indigo-600"
                : "bg-cyan-400/20 text-cyan-300"
            }`}
          >
            <Compass className="h-4 w-4" />
          </span>
          <div className="min-w-0">
            <p className="text-xs font-bold tracking-tight">{title}</p>
            <ul
              className={`mt-1 space-y-1 text-[11.5px] leading-relaxed ${
                isLight ? "text-slate-600" : "text-slate-300"
              }`}
            >
              {tips.map((tip) => (
                <li key={tip} className="flex items-start gap-1.5">
                  <span className="mt-1 h-1 w-1 shrink-0 rounded-full bg-current opacity-60" />
                  <span>{tip}</span>
                </li>
              ))}
            </ul>
          </div>
        </div>

        <button
          type="button"
          onClick={handleDismiss}
          aria-label="Dismiss section tip"
          className={`inline-flex shrink-0 items-center gap-1 rounded-full border px-2.5 py-1 text-[10.5px] font-bold transition ${
            isLight
              ? "border-indigo-200 bg-white text-indigo-700 hover:bg-indigo-100"
              : "border-cyan-400/30 bg-[#0D1629] text-cyan-200 hover:bg-cyan-500/20"
          }`}
        >
          <span>Got it</span>
          <X className="h-3 w-3" />
        </button>
      </div>
    </div>
  );
}
