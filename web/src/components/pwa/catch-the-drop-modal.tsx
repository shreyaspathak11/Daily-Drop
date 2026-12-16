"use client";

import { useCallback, useEffect, useRef, useState } from "react";
import Link from "next/link";
import {
  ArrowRight,
  Check,
  CheckCircle2,
  Droplets,
  Flame,
  Loader2,
  Share2,
  Sparkles,
  Wind,
  X,
  XCircle,
} from "lucide-react";

import { usePreferences } from "@/components/settings/preferences-provider";
import {
  buildShareScorecard,
  calculateRunXp,
  calculateStreak,
  DROP_RANK_TIERS,
  getPlayerRank,
  getTodayIstEditionDate,
  type DailyGameResponse,
  type DailyGameStats,
  type GameRound,
} from "@/lib/game-ranks";

interface CatchTheDropModalProps {
  open: boolean;
  onClose: () => void;
  onJumpToDrop?: (dropId: string) => void;
}

const LOCAL_HISTORY_KEY = "dd_catch_drop_history_v1";
const DROP_DURATION_MS = 10_000;

interface LocalScoreEntry {
  editionDate: string;
  score: number;
  totalRounds: number;
  xpEarned: number;
  results: boolean[];
}

function readLocalStats(editionDate: string): DailyGameStats {
  try {
    const raw = window.localStorage.getItem(LOCAL_HISTORY_KEY);
    const list: LocalScoreEntry[] = raw ? JSON.parse(raw) : [];
    if (!Array.isArray(list) || list.length === 0) {
      return {
        streak: 0,
        totalXp: 0,
        gamesPlayed: 0,
        playedToday: false,
        todayScore: null,
        todayResults: [],
      };
    }
    const todayEntry = list.find((item) => item.editionDate === editionDate);
    return {
      streak: calculateStreak(
        list.map((i) => i.editionDate),
        editionDate
      ),
      totalXp: list.reduce((sum, i) => sum + (i.xpEarned || 0), 0),
      gamesPlayed: list.length,
      playedToday: Boolean(todayEntry),
      todayScore: todayEntry?.score ?? null,
      todayResults: todayEntry?.results ?? [],
    };
  } catch {
    return {
      streak: 0,
      totalXp: 0,
      gamesPlayed: 0,
      playedToday: false,
      todayScore: null,
      todayResults: [],
    };
  }
}

function saveLocalScore(entry: LocalScoreEntry): DailyGameStats {
  try {
    const raw = window.localStorage.getItem(LOCAL_HISTORY_KEY);
    const prev: LocalScoreEntry[] = raw ? JSON.parse(raw) : [];
    const filtered = Array.isArray(prev)
      ? prev.filter((item) => item.editionDate !== entry.editionDate)
      : [];
    const next = [entry, ...filtered].slice(0, 90);
    window.localStorage.setItem(LOCAL_HISTORY_KEY, JSON.stringify(next));
  } catch {
    // Ignore storage errors
  }
  return readLocalStats(entry.editionDate);
}

export function CatchTheDropModal({
  open,
  onClose,
  onJumpToDrop,
}: CatchTheDropModalProps) {
  const { preferences } = usePreferences();
  const isLight = preferences.theme === "light";

  const [loading, setLoading] = useState(false);
  const [editionDate, setEditionDate] = useState(getTodayIstEditionDate());
  const [rounds, setRounds] = useState<GameRound[]>([]);
  const [stats, setStats] = useState<DailyGameStats>({
    streak: 0,
    totalXp: 0,
    gamesPlayed: 0,
    playedToday: false,
    todayScore: null,
    todayResults: [],
  });

  const [phase, setPhase] = useState<"intro" | "playing" | "feedback" | "summary">("intro");
  const [roundIdx, setRoundIdx] = useState(0);
  const [results, setResults] = useState<boolean[]>([]);
  const [dropProgress, setDropProgress] = useState(0); // 0..100 vertical fall
  const [lastOutcome, setLastOutcome] = useState<{
    correct: boolean;
    action: "catch" | "pop" | "timeout";
    round: GameRound;
  } | null>(null);
  const [earnedXp, setEarnedXp] = useState(0);
  const [copiedShare, setCopiedShare] = useState(false);

  const rafRef = useRef<number | null>(null);
  const roundStartRef = useRef<number>(0);

  const stopFallLoop = useCallback(() => {
    if (rafRef.current !== null) {
      cancelAnimationFrame(rafRef.current);
      rafRef.current = null;
    }
  }, []);

  useEffect(() => {
    if (!open) {
      stopFallLoop();
      return;
    }
    let cancelled = false;
    setLoading(true);
    fetch("/api/game/today", { cache: "no-store" })
      .then((res) => (res.ok ? res.json() : null))
      .then((data: DailyGameResponse | null) => {
        if (cancelled || !data) return;
        setEditionDate(data.edition_date);
        setRounds(data.rounds || []);
        const local = readLocalStats(data.edition_date);
        const merged: DailyGameStats =
          data.stats.totalXp >= local.totalXp ? data.stats : local;
        setStats(merged);
        if (merged.playedToday && merged.todayResults.length > 0) {
          setResults(merged.todayResults);
          setEarnedXp(
            calculateRunXp(merged.todayScore ?? 0, data.rounds.length || 6)
          );
          setPhase("summary");
        } else {
          setPhase("intro");
        }
      })
      .catch(() => undefined)
      .finally(() => {
        if (!cancelled) setLoading(false);
      });

    return () => {
      cancelled = true;
      stopFallLoop();
    };
  }, [open, stopFallLoop]);

  const finishGame = useCallback(
    async (finalResults: boolean[]) => {
      const score = finalResults.filter(Boolean).length;
      const totalRounds = rounds.length || finalResults.length || 6;
      const xp = calculateRunXp(score, totalRounds);
      setEarnedXp(xp);
      setPhase("summary");

      const localUpdated = saveLocalScore({
        editionDate,
        score,
        totalRounds,
        xpEarned: xp,
        results: finalResults,
      });
      setStats(localUpdated);

      try {
        const resp = await fetch("/api/game/today", {
          method: "POST",
          headers: { "Content-Type": "application/json" },
          body: JSON.stringify({
            editionDate,
            score,
            totalRounds,
            results: finalResults,
          }),
        });
        if (resp.ok) {
          const saved = (await resp.json()) as {
            saved?: boolean;
            stats?: DailyGameStats;
          };
          if (saved.saved && saved.stats) {
            setStats(saved.stats);
          }
        }
      } catch {
        // Local stats already updated cleanly
      }
    },
    [editionDate, rounds.length]
  );

  const handleAnswer = useCallback(
    (action: "catch" | "pop" | "timeout") => {
      stopFallLoop();
      const round = rounds[roundIdx];
      if (!round) return;

      const correct =
        action === "timeout"
          ? false
          : action === "catch"
          ? round.is_real
          : !round.is_real;

      setResults((prev) => [...prev, correct]);
      setLastOutcome({ correct, action, round });
      setPhase("feedback");
    },
    [roundIdx, rounds, stopFallLoop]
  );

  // Smooth 60fps falling droplet animation during playing phase
  useEffect(() => {
    if (!open || phase !== "playing") {
      stopFallLoop();
      return;
    }

    setDropProgress(0);
    roundStartRef.current = performance.now();

    const tick = (now: number) => {
      const elapsed = now - roundStartRef.current;
      const pct = Math.min(100, (elapsed / DROP_DURATION_MS) * 100);
      setDropProgress(pct);
      if (pct >= 100) {
        handleAnswer("timeout");
        return;
      }
      rafRef.current = requestAnimationFrame(tick);
    };

    rafRef.current = requestAnimationFrame(tick);
    return () => stopFallLoop();
  }, [open, phase, roundIdx, handleAnswer, stopFallLoop]);

  const startFreshRun = () => {
    setRoundIdx(0);
    setResults([]);
    setLastOutcome(null);
    setDropProgress(0);
    setPhase("playing");
  };

  const advanceRound = () => {
    const nextIdx = roundIdx + 1;
    if (nextIdx >= rounds.length) {
      void finishGame(results);
    } else {
      setRoundIdx(nextIdx);
      setLastOutcome(null);
      setPhase("playing");
    }
  };

  const rankInfo = getPlayerRank(stats.totalXp);
  const currentRound = rounds[roundIdx] ?? null;
  const correctSoFar = results.filter(Boolean).length;
  const fillPct =
    rounds.length > 0 ? Math.round((correctSoFar / rounds.length) * 100) : 0;

  const handleShareScore = async () => {
    const text = buildShareScorecard({
      editionDate,
      score: correctSoFar,
      totalRounds: rounds.length || results.length || 6,
      results,
      streak: Math.max(1, stats.streak),
      rank: rankInfo.current,
      appUrl: window.location.origin,
    });
    try {
      if (navigator.share) {
        await navigator.share({
          title: "Daily Drop — Catch the Drop",
          text,
        });
      } else {
        await navigator.clipboard.writeText(text);
        setCopiedShare(true);
        setTimeout(() => setCopiedShare(false), 2000);
      }
    } catch {
      // Dismissed share sheet
    }
  };

  if (!open) return null;

  return (
    <div
      className="fixed inset-0 z-50 flex items-end justify-center bg-slate-950/75 p-2.5 backdrop-blur-md sm:items-center"
      onClick={onClose}
      role="dialog"
      aria-modal="true"
      aria-label="Catch the Drop Daily Game"
    >
      <div
        onClick={(e) => e.stopPropagation()}
        className={`flex max-h-[90dvh] w-full max-w-md flex-col overflow-hidden rounded-[28px] border shadow-2xl ${
          isLight
            ? "border-slate-200 bg-white text-slate-900"
            : "border-cyan-400/20 bg-[#0A1224] text-slate-100"
        }`}
      >
        {/* Header with Streak & Rank */}
        <div
          className={`flex items-center justify-between border-b px-4 py-3.5 ${
            isLight ? "border-slate-100" : "border-white/[0.08]"
          }`}
        >
          <div className="flex items-center gap-2.5">
            <span className="flex h-9 w-9 items-center justify-center rounded-xl bg-gradient-to-br from-sky-400 via-blue-500 to-indigo-600 text-white shadow-md">
              <Droplets className="h-5 w-5" />
            </span>
            <div>
              <h2 className="text-sm font-extrabold tracking-tight">
                Catch the Drop
              </h2>
              <div className="mt-0.5 flex items-center gap-2 text-[11px] font-semibold">
                <span className="inline-flex items-center gap-0.5 text-amber-500">
                  <Flame className="h-3 w-3 fill-current" />
                  {stats.streak}d streak
                </span>
                <span className="opacity-40">·</span>
                <span className={isLight ? "text-indigo-600" : "text-cyan-300"}>
                  {rankInfo.current.emoji} {rankInfo.current.name}
                </span>
              </div>
            </div>
          </div>

          <button
            type="button"
            onClick={onClose}
            aria-label="Close game"
            className={`flex h-8 w-8 items-center justify-center rounded-full border transition ${
              isLight
                ? "border-slate-200 text-slate-500 hover:bg-slate-100"
                : "border-white/10 text-slate-400 hover:bg-white/10"
            }`}
          >
            <X className="h-4 w-4" />
          </button>
        </div>

        {/* Body */}
        <div className="flex-1 overflow-y-auto px-4 py-4">
          {loading ? (
            <div className="flex flex-col items-center justify-center py-16 text-center">
              <Loader2 className="h-7 w-7 animate-spin text-sky-400" />
              <p className="mt-3 text-xs font-semibold opacity-75">
                Distilling today&apos;s news droplets...
              </p>
            </div>
          ) : rounds.length === 0 ? (
            <div className="py-12 text-center">
              <p className="text-sm font-semibold">
                Today&apos;s droplets aren&apos;t ready yet.
              </p>
              <p className="mt-1 text-xs opacity-65">
                Check back right after today&apos;s stories publish!
              </p>
            </div>
          ) : phase === "intro" ? (
            <div className="space-y-4">
              <div
                className={`rounded-2xl border p-4 text-center ${
                  isLight
                    ? "border-sky-200 bg-gradient-to-b from-sky-50 to-indigo-50/60"
                    : "border-cyan-400/20 bg-gradient-to-b from-cyan-500/10 to-indigo-500/10"
                }`}
              >
                <div className="mx-auto flex h-14 w-14 items-center justify-center rounded-full bg-gradient-to-tr from-sky-400 to-indigo-500 text-2xl shadow-lg">
                  💧
                </div>
                <h3 className="mt-3 text-lg font-extrabold tracking-tight">
                  60-Second News Arcade
                </h3>
                <p
                  className={`mt-1.5 text-xs leading-relaxed ${
                    isLight ? "text-slate-600" : "text-slate-300"
                  }`}
                >
                  {rounds.length} falling droplets from today&apos;s headlines —
                  some are <strong>Real News</strong>, some are{" "}
                  <strong>Clever Myths</strong>. Catch the real drops into your
                  glass &amp; pop the fakes!
                </p>
              </div>

              {/* Rank Ladder Preview */}
              <div
                className={`rounded-2xl border p-3.5 ${
                  isLight
                    ? "border-slate-200 bg-slate-50"
                    : "border-white/[0.08] bg-white/[0.03]"
                }`}
              >
                <div className="flex items-center justify-between text-[11px] font-bold">
                  <span>
                    {rankInfo.current.emoji} {rankInfo.current.name} (
                    {stats.totalXp} XP)
                  </span>
                  <span className="opacity-70">
                    {rankInfo.next
                      ? `${rankInfo.xpToNext} XP to ${rankInfo.next.emoji} ${rankInfo.next.name}`
                      : "Max Rank Reached!"}
                  </span>
                </div>
                <div
                  className={`mt-2 h-2 w-full overflow-hidden rounded-full ${
                    isLight ? "bg-slate-200" : "bg-white/10"
                  }`}
                >
                  <div
                    className={`h-full rounded-full bg-gradient-to-r transition-all duration-500 ${rankInfo.current.accentClass}`}
                    style={{ width: `${rankInfo.progressPct}%` }}
                  />
                </div>
                <div className="mt-2.5 flex items-center justify-between text-[10px] font-semibold opacity-75">
                  {DROP_RANK_TIERS.map((tier) => (
                    <span
                      key={tier.id}
                      className={
                        tier.id === rankInfo.current.id
                          ? isLight
                            ? "font-extrabold text-indigo-600 opacity-100"
                            : "font-extrabold text-cyan-300 opacity-100"
                          : ""
                      }
                    >
                      {tier.emoji} {tier.name}
                    </span>
                  ))}
                </div>
              </div>

              <button
                type="button"
                onClick={startFreshRun}
                className="flex w-full items-center justify-center gap-2 rounded-full bg-gradient-to-r from-sky-500 via-blue-500 to-indigo-600 py-3 text-sm font-extrabold text-white shadow-lg transition hover:brightness-110 active:scale-[0.98]"
              >
                <Sparkles className="h-4 w-4" />
                Play Today&apos;s {rounds.length} Drops
              </button>
            </div>
          ) : phase === "playing" && currentRound ? (
            <div className="space-y-3.5">
              {/* Round progress pills */}
              <div className="flex items-center justify-between gap-2">
                <span className="font-mono text-[11px] font-bold opacity-70">
                  DROP {roundIdx + 1} / {rounds.length}
                </span>
                <div className="flex items-center gap-1">
                  {rounds.map((r, i) => (
                    <span
                      key={r.id}
                      className={`h-2 w-5 rounded-full transition-all ${
                        i < results.length
                          ? results[i]
                            ? "bg-emerald-400"
                            : "bg-rose-400"
                          : i === roundIdx
                          ? "bg-sky-400"
                          : isLight
                          ? "bg-slate-200"
                          : "bg-white/10"
                      }`}
                    />
                  ))}
                </div>
              </div>

              {/* Falling Droplet Arena + Filling Liquid Glass */}
              <div
                className={`relative h-[260px] w-full overflow-hidden rounded-3xl border ${
                  isLight
                    ? "border-sky-200 bg-gradient-to-b from-sky-50 via-white to-blue-50"
                    : "border-cyan-400/20 bg-gradient-to-b from-[#0C1933] via-[#0B1328] to-[#081022]"
                }`}
              >
                {/* Falling Droplet Card */}
                <div
                  className="absolute inset-x-4 z-20 transition-none"
                  style={{
                    top: `${6 + dropProgress * 0.44}%`,
                  }}
                >
                  <div
                    className={`mx-auto max-w-[320px] rounded-[24px] border p-3.5 text-center shadow-xl ${
                      isLight
                        ? "border-sky-300 bg-white/95 text-slate-900 shadow-sky-200/60"
                        : "border-cyan-400/40 bg-[#12203E]/95 text-white shadow-cyan-950/60"
                    }`}
                  >
                    <div className="mb-1.5 flex items-center justify-center gap-1.5">
                      <span className="text-base leading-none">💧</span>
                      <span
                        className={`rounded-full px-2 py-0.5 font-mono text-[10px] font-bold uppercase ${
                          isLight
                            ? "bg-sky-100 text-sky-700"
                            : "bg-cyan-400/20 text-cyan-200"
                        }`}
                      >
                        {currentRound.source_tag}
                      </span>
                    </div>
                    <p className="text-[14px] font-bold leading-snug">
                      {currentRound.claim}
                    </p>
                  </div>
                </div>

                {/* Liquid Glass Fill Level at Bottom */}
                <div
                  className="pointer-events-none absolute inset-x-0 bottom-0 z-10 transition-all duration-500"
                  style={{ height: `${Math.max(12, fillPct * 0.55)}%` }}
                >
                  <div className="h-full w-full bg-gradient-to-t from-blue-600/50 via-sky-400/35 to-cyan-300/20 backdrop-blur-[1px]" />
                  <div className="absolute inset-x-0 top-0 h-[2px] bg-gradient-to-r from-transparent via-cyan-300/80 to-transparent" />
                </div>

                {/* Countdown thin bar */}
                <div className="absolute inset-x-0 top-0 z-30 h-1 bg-black/10">
                  <div
                    className="h-full bg-gradient-to-r from-sky-400 to-indigo-500"
                    style={{ width: `${100 - dropProgress}%` }}
                  />
                </div>
              </div>

              {/* Catch vs Pop Controls */}
              <div className="grid grid-cols-2 gap-2.5">
                <button
                  type="button"
                  onClick={() => handleAnswer("catch")}
                  className="flex items-center justify-center gap-2 rounded-2xl border border-emerald-400/40 bg-emerald-500/15 py-3.5 text-sm font-extrabold text-emerald-500 transition hover:bg-emerald-500/25 active:scale-95"
                >
                  <span>💧</span>
                  <span>Catch (Real)</span>
                </button>
                <button
                  type="button"
                  onClick={() => handleAnswer("pop")}
                  className="flex items-center justify-center gap-2 rounded-2xl border border-rose-400/40 bg-rose-500/15 py-3.5 text-sm font-extrabold text-rose-500 transition hover:bg-rose-500/25 active:scale-95"
                >
                  <Wind className="h-4 w-4" />
                  <span>Pop (Myth)</span>
                </button>
              </div>
            </div>
          ) : phase === "feedback" && lastOutcome ? (
            <div className="space-y-4 py-2">
              <div
                className={`rounded-3xl border p-5 text-center ${
                  lastOutcome.correct
                    ? isLight
                      ? "border-emerald-200 bg-emerald-50/80"
                      : "border-emerald-400/35 bg-emerald-500/10"
                    : isLight
                    ? "border-rose-200 bg-rose-50/80"
                    : "border-rose-400/35 bg-rose-500/10"
                }`}
              >
                {lastOutcome.correct ? (
                  <CheckCircle2 className="mx-auto h-10 w-10 text-emerald-500" />
                ) : (
                  <XCircle className="mx-auto h-10 w-10 text-rose-500" />
                )}

                <h3 className="mt-2.5 text-base font-extrabold">
                  {lastOutcome.action === "timeout"
                    ? "Droplet slipped away!"
                    : lastOutcome.correct
                    ? lastOutcome.round.is_real
                      ? "💧 Caught! Real News (+20 XP)"
                      : "💨 Myth Busted! (+20 XP)"
                    : lastOutcome.round.is_real
                    ? "Oops — that was actually Real!"
                    : "Gotcha — that was a Myth!"}
                </h3>

                <p
                  className={`mt-2 text-xs leading-relaxed ${
                    isLight ? "text-slate-700" : "text-slate-200"
                  }`}
                >
                  {lastOutcome.round.explanation}
                </p>
              </div>

              <button
                type="button"
                onClick={advanceRound}
                className="flex w-full items-center justify-center gap-2 rounded-full bg-gradient-to-r from-sky-500 to-indigo-600 py-3 text-sm font-extrabold text-white shadow-md transition hover:brightness-110 active:scale-[0.98]"
              >
                <span>
                  {roundIdx + 1 >= rounds.length
                    ? "See My Daily Rank"
                    : "Next Drop"}
                </span>
                <ArrowRight className="h-4 w-4" />
              </button>
            </div>
          ) : (
            /* Summary Screen: Filled Glass + Rank Ladder + Streak + Shareable Scorecard + Story Links */
            <div className="space-y-4">
              <div
                className={`rounded-3xl border p-4 text-center ${
                  isLight
                    ? "border-sky-200 bg-gradient-to-b from-sky-50 to-indigo-50/50"
                    : "border-cyan-400/25 bg-gradient-to-b from-cyan-500/10 to-indigo-500/10"
                }`}
              >
                <div className="flex items-center justify-center gap-1.5 text-xl">
                  {results.map((ok, i) => (
                    <span key={i}>{ok ? "💧" : "❌"}</span>
                  ))}
                </div>
                <h3 className="mt-2 text-xl font-extrabold tracking-tight">
                  {correctSoFar} / {rounds.length || results.length} Caught
                </h3>
                <p className="mt-1 text-xs font-semibold opacity-75">
                  +{earnedXp} XP · 🔥 {Math.max(1, stats.streak)}-day streak ·{" "}
                  {rankInfo.current.emoji} {rankInfo.current.name}
                </p>

                {/* Rank Progress */}
                <div className="mt-3 text-left">
                  <div className="flex items-center justify-between text-[11px] font-bold">
                    <span>
                      {rankInfo.current.emoji} {rankInfo.current.name} (
                      {stats.totalXp} XP)
                    </span>
                    <span className="opacity-70">
                      {rankInfo.next
                        ? `${rankInfo.xpToNext} XP → ${rankInfo.next.emoji} ${rankInfo.next.name}`
                        : "🌊 Top Rank!"}
                    </span>
                  </div>
                  <div
                    className={`mt-1.5 h-2 w-full overflow-hidden rounded-full ${
                      isLight ? "bg-white" : "bg-white/10"
                    }`}
                  >
                    <div
                      className={`h-full rounded-full bg-gradient-to-r transition-all duration-700 ${rankInfo.current.accentClass}`}
                      style={{ width: `${rankInfo.progressPct}%` }}
                    />
                  </div>
                </div>

                <div className="mt-4 flex items-center gap-2">
                  <button
                    type="button"
                    onClick={() => void handleShareScore()}
                    className="flex flex-1 items-center justify-center gap-1.5 rounded-full bg-gradient-to-r from-sky-500 to-indigo-600 py-2.5 text-xs font-extrabold text-white shadow-md transition hover:brightness-110 active:scale-95"
                  >
                    {copiedShare ? (
                      <>
                        <Check className="h-3.5 w-3.5" />
                        Score Copied!
                      </>
                    ) : (
                      <>
                        <Share2 className="h-3.5 w-3.5" />
                        Share Scorecard
                      </>
                    )}
                  </button>
                  <button
                    type="button"
                    onClick={startFreshRun}
                    className={`rounded-full border px-4 py-2.5 text-xs font-bold transition ${
                      isLight
                        ? "border-slate-300 bg-white text-slate-700 hover:bg-slate-50"
                        : "border-white/15 bg-white/[0.06] text-slate-200 hover:bg-white/10"
                    }`}
                  >
                    Replay
                  </button>
                </div>
              </div>

              {/* Story Recap Links */}
              <div className="space-y-2">
                <p className="text-[11px] font-bold uppercase tracking-wider opacity-60">
                  Today&apos;s Stories Behind the Drops
                </p>
                {rounds.map((r, idx) => (
                  <div
                    key={r.id}
                    className={`flex items-start justify-between gap-2.5 rounded-2xl border p-3 text-left ${
                      isLight
                        ? "border-slate-200 bg-slate-50/70"
                        : "border-white/[0.08] bg-white/[0.03]"
                    }`}
                  >
                    <div className="min-w-0 flex-1">
                      <p className="text-xs font-bold">
                        {results[idx] ? "💧" : "❌"}{" "}
                        <span className="opacity-70">
                          [{r.is_real ? "REAL" : "MYTH"}]
                        </span>{" "}
                        {r.claim}
                      </p>
                      <p className="mt-1 text-[11px] leading-relaxed opacity-75">
                        {r.explanation}
                      </p>
                    </div>
                    {r.drop_id &&
                      (onJumpToDrop ? (
                        <button
                          type="button"
                          onClick={() => {
                            onJumpToDrop(r.drop_id!);
                            onClose();
                          }}
                          className="shrink-0 rounded-full border border-sky-400/30 bg-sky-500/15 px-2.5 py-1 text-[10.5px] font-bold text-sky-500"
                        >
                          Read
                        </button>
                      ) : (
                        <Link
                          href={`/drop/${r.drop_id}`}
                          onClick={onClose}
                          className="shrink-0 rounded-full border border-sky-400/30 bg-sky-500/15 px-2.5 py-1 text-[10.5px] font-bold text-sky-500"
                        >
                          Read
                        </Link>
                      ))}
                  </div>
                ))}
              </div>
            </div>
          )}
        </div>
      </div>
    </div>
  );
}
