"use client";

import { BookOpen, CheckCircle2, Share2, Zap } from "lucide-react";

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
    ? "border-sky-200/80 bg-sky-50/55"
    : "border-white/10 bg-white/[0.04]";
  const doneRowBg = isLight
    ? "border-emerald-200 bg-emerald-50/70"
    : "border-emerald-400/25 bg-emerald-500/10";
  const subText = isLight ? "text-slate-500" : "text-slate-400";

  return (
    <div className="space-y-2 text-left">
      <div className="flex items-center justify-between px-0.5">
        <span
          className={`text-xs font-extrabold ${
            isLight ? "text-slate-800" : "text-white"
          }`}
        >
          ⚡ Play More &amp; Daily Quests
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
          +{earnedBonus} / {MAX_DAILY_BONUS_XP} XP
        </span>
      </div>

      {/* Quest 1: Storm Rush (+10 XP) */}
      <div
        className={`flex items-center justify-between gap-2.5 rounded-2xl border p-3 transition ${
          rushDone ? doneRowBg : rowBg
        }`}
      >
        <div className="flex min-w-0 items-center gap-2.5">
          <span
            className={`flex h-9 w-9 shrink-0 items-center justify-center rounded-xl ${
              rushDone
                ? "bg-emerald-500/20 text-emerald-500"
                : isLight
                ? "bg-amber-100 text-amber-600"
                : "bg-amber-500/20 text-amber-300"
            }`}
          >
            {rushDone ? (
              <CheckCircle2 className="h-4.5 w-4.5" />
            ) : (
              <Zap className="h-4.5 w-4.5" />
            )}
          </span>
          <div className="min-w-0">
            <p className="truncate text-xs font-extrabold">
              Storm Rush · 10 Fast Drops
            </p>
            <p className={`text-[10.5px] ${subText}`}>
              {rushDone
                ? `+${MAX_STORM_RUSH_XP}/${MAX_STORM_RUSH_XP} XP maxed today · Replay anytime!`
                : rushBestXp > 0
                ? `+${rushBestXp}/${MAX_STORM_RUSH_XP} XP earned · Beat your score for more!`
                : "3 hearts ❤️❤️❤️ · 1 XP per correct drop (up to +10 XP)"}
            </p>
          </div>
        </div>

        <button
          type="button"
          disabled={!canPlayRush}
          onClick={onStartStormRush}
          className={`shrink-0 rounded-full px-3 py-1.5 text-[11px] font-extrabold transition active:scale-95 disabled:opacity-45 ${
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
            ? `${rushBestXp}/10 · Go`
            : "Up to +10 XP"}
        </button>
      </div>

      {/* Quest 2: Read 2 Stories (+3 XP) */}
      <div
        className={`flex items-center justify-between gap-2.5 rounded-2xl border p-2.5 transition ${
          readDone ? doneRowBg : rowBg
        }`}
      >
        <div className="flex min-w-0 items-center gap-2.5">
          <span
            className={`flex h-8 w-8 shrink-0 items-center justify-center rounded-xl ${
              readDone
                ? "bg-emerald-500/20 text-emerald-500"
                : isLight
                ? "bg-sky-100 text-sky-600"
                : "bg-sky-500/20 text-sky-300"
            }`}
          >
            {readDone ? (
              <CheckCircle2 className="h-4 w-4" />
            ) : (
              <BookOpen className="h-4 w-4" />
            )}
          </span>
          <div className="min-w-0">
            <p className="truncate text-xs font-bold">
              Read 2 Headlines ({Math.min(2, readsToday)}/2)
            </p>
            <p className={`text-[10px] ${subText}`}>
              Tap Read on stories below
            </p>
          </div>
        </div>
        <span
          className={`shrink-0 rounded-full px-2.5 py-1 font-mono text-[10.5px] font-extrabold ${
            readDone
              ? isLight
                ? "bg-emerald-100 text-emerald-700"
                : "bg-emerald-500/20 text-emerald-300"
              : isLight
              ? "bg-white text-sky-700"
              : "bg-white/10 text-cyan-200"
          }`}
        >
          {readDone ? "Done" : "+3 XP"}
        </span>
      </div>

      {/* Quest 3: Share Score (+2 XP) */}
      <div
        className={`flex items-center justify-between gap-2.5 rounded-2xl border p-2.5 transition ${
          shareDone ? doneRowBg : rowBg
        }`}
      >
        <div className="flex min-w-0 items-center gap-2.5">
          <span
            className={`flex h-8 w-8 shrink-0 items-center justify-center rounded-xl ${
              shareDone
                ? "bg-emerald-500/20 text-emerald-500"
                : isLight
                ? "bg-violet-100 text-violet-600"
                : "bg-violet-500/20 text-violet-300"
            }`}
          >
            {shareDone ? (
              <CheckCircle2 className="h-4 w-4" />
            ) : (
              <Share2 className="h-4 w-4" />
            )}
          </span>
          <div className="min-w-0">
            <p className="truncate text-xs font-bold">Share Your Scorecard</p>
            <p className={`text-[10px] ${subText}`}>
              Challenge a friend to beat your score
            </p>
          </div>
        </div>
        {shareDone ? (
          <span
            className={`shrink-0 rounded-full px-2.5 py-1 font-mono text-[10.5px] font-extrabold ${
              isLight
                ? "bg-emerald-100 text-emerald-700"
                : "bg-emerald-500/20 text-emerald-300"
            }`}
          >
            Done
          </span>
        ) : (
          <button
            type="button"
            onClick={onShareScore}
            className={`shrink-0 rounded-full px-2.5 py-1 font-mono text-[10.5px] font-extrabold transition active:scale-95 ${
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
