"use client";

import { BookOpen, Check, Share2, Zap } from "lucide-react";

import {
  calculateBonusXpFromQuests,
  extractStormRushBestXp,
  MAX_DAILY_BONUS_XP,
  MAX_STORM_RUSH_XP,
} from "@/lib/game-ranks";

interface DailyQuestsCardProps {
  completedQuests: string[];
  readsToday: number;
  isLight: boolean;
  canPlayRush: boolean;
  onStartStormRush: () => void;
  onShareScore: () => void;
}

export function DailyQuestsCard({
  completedQuests,
  readsToday,
  isLight,
  canPlayRush,
  onStartStormRush,
  onShareScore,
}: DailyQuestsCardProps) {
  const rushBestXp = extractStormRushBestXp(completedQuests);
  const rushDone = rushBestXp >= MAX_STORM_RUSH_XP;
  const readDone = completedQuests.includes("read_2");
  const shareDone = completedQuests.includes("share_score");
  const earnedBonus = calculateBonusXpFromQuests(completedQuests);

  const rowBg = isLight
    ? "border-sky-200/80 bg-sky-50/50"
    : "border-white/10 bg-white/[0.04]";
  const doneRowBg = isLight
    ? "border-emerald-200 bg-emerald-50/70"
    : "border-emerald-400/25 bg-emerald-500/10";

  return (
    <div className="space-y-2 text-left">
      <div className="flex items-center justify-between px-0.5">
        <span
          className={`text-xs font-extrabold ${
            isLight ? "text-slate-800" : "text-white"
          }`}
        >
          ⚡ Bonus XP
        </span>
        <span
          className={`rounded-full px-2 py-0.5 font-mono text-[10px] font-extrabold ${
            earnedBonus >= MAX_DAILY_BONUS_XP
              ? isLight
                ? "bg-emerald-100 text-emerald-700"
                : "bg-emerald-500/20 text-emerald-300"
              : isLight
              ? "bg-sky-100 text-sky-700"
              : "bg-sky-500/20 text-sky-200"
          }`}
        >
          +{earnedBonus}/{MAX_DAILY_BONUS_XP} XP
        </span>
      </div>

      {/* Storm Rush */}
      <div
        className={`flex items-center justify-between gap-2 rounded-2xl border px-3 py-2.5 transition ${
          rushDone ? doneRowBg : rowBg
        }`}
      >
        <div className="flex min-w-0 items-center gap-2.5">
          <span
            className={`flex h-8 w-8 shrink-0 items-center justify-center rounded-xl ${
              rushDone
                ? "bg-emerald-500/20 text-emerald-500"
                : isLight
                ? "bg-amber-100 text-amber-600"
                : "bg-amber-500/20 text-amber-300"
            }`}
          >
            {rushDone ? (
              <Check className="h-4 w-4 stroke-[2.8]" />
            ) : (
              <Zap className="h-4 w-4" />
            )}
          </span>
          <p className="truncate text-xs font-extrabold">
            Storm Rush · ❤️❤️❤️
          </p>
        </div>

        <button
          type="button"
          disabled={!canPlayRush}
          onClick={onStartStormRush}
          className={`shrink-0 rounded-full px-3 py-1 text-[11px] font-extrabold transition active:scale-95 disabled:opacity-45 ${
            rushDone
              ? isLight
                ? "border border-emerald-300 bg-white text-emerald-700"
                : "border border-emerald-400/35 bg-emerald-500/15 text-emerald-200"
              : "bg-gradient-to-r from-amber-400 via-orange-400 to-rose-400 text-slate-950 shadow-sm hover:brightness-105"
          }`}
        >
          {rushDone
            ? "Replay"
            : rushBestXp > 0
            ? `${rushBestXp}/10 · Play`
            : "+10 XP"}
        </button>
      </div>

      {/* Read 2 Stories */}
      <div
        className={`flex items-center justify-between gap-2 rounded-2xl border px-3 py-2 transition ${
          readDone ? doneRowBg : rowBg
        }`}
      >
        <div className="flex min-w-0 items-center gap-2.5">
          <span
            className={`flex h-7 w-7 shrink-0 items-center justify-center rounded-lg ${
              readDone
                ? "bg-emerald-500/20 text-emerald-500"
                : isLight
                ? "bg-sky-100 text-sky-600"
                : "bg-sky-500/20 text-sky-300"
            }`}
          >
            {readDone ? (
              <Check className="h-3.5 w-3.5 stroke-[2.8]" />
            ) : (
              <BookOpen className="h-3.5 w-3.5" />
            )}
          </span>
          <p className="truncate text-xs font-bold">
            Read 2 Stories ({Math.min(2, readsToday)}/2)
          </p>
        </div>
        <span
          className={`shrink-0 rounded-full px-2.5 py-0.5 font-mono text-[10.5px] font-extrabold ${
            readDone
              ? isLight
                ? "bg-emerald-100 text-emerald-700"
                : "bg-emerald-500/20 text-emerald-300"
              : isLight
              ? "bg-white text-sky-700"
              : "bg-white/10 text-cyan-200"
          }`}
        >
          {readDone ? "✓" : "+3 XP"}
        </span>
      </div>

      {/* Share Score */}
      <div
        className={`flex items-center justify-between gap-2 rounded-2xl border px-3 py-2 transition ${
          shareDone ? doneRowBg : rowBg
        }`}
      >
        <div className="flex min-w-0 items-center gap-2.5">
          <span
            className={`flex h-7 w-7 shrink-0 items-center justify-center rounded-lg ${
              shareDone
                ? "bg-emerald-500/20 text-emerald-500"
                : isLight
                ? "bg-violet-100 text-violet-600"
                : "bg-violet-500/20 text-violet-300"
            }`}
          >
            {shareDone ? (
              <Check className="h-3.5 w-3.5 stroke-[2.8]" />
            ) : (
              <Share2 className="h-3.5 w-3.5" />
            )}
          </span>
          <p className="truncate text-xs font-bold">Share Score</p>
        </div>
        {shareDone ? (
          <span
            className={`shrink-0 rounded-full px-2.5 py-0.5 font-mono text-[10.5px] font-extrabold ${
              isLight
                ? "bg-emerald-100 text-emerald-700"
                : "bg-emerald-500/20 text-emerald-300"
            }`}
          >
            ✓
          </span>
        ) : (
          <button
            type="button"
            onClick={onShareScore}
            className={`shrink-0 rounded-full px-2.5 py-0.5 font-mono text-[10.5px] font-extrabold transition active:scale-95 ${
              isLight
                ? "bg-violet-600 text-white"
                : "bg-violet-500/30 text-violet-100"
            }`}
          >
            +2 XP
          </button>
        )}
      </div>
    </div>
  );
}
