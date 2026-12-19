"use client";

import { useCallback, useEffect, useRef, useState } from "react";
import Link from "next/link";
import {
  ArrowDown,
  ArrowRight,
  BookOpen,
  Check,
  Flame,
  HelpCircle,
  Loader2,
  Share2,
  Timer,
  Trophy,
  Waves,
  X,
} from "lucide-react";

import {
  useDailyGameQuery,
  useSubmitGameScoreMutation,
} from "@/hooks/use-daily-queries";
import {
  CatchTheDropCanvasEngine,
  type DropActionOutcome,
} from "@/lib/game/catch-the-drop-engine";
import {
  buildShareScorecard,
  calculateNetXpAndPenalty,
  calculateRunXp,
  calculateStreak,
  DROP_RANK_TIERS,
  getPlayerRank,
  getTodayIstEditionDate,
  type DailyGameStats,
  type GameRound,
  type LeaderboardEntry,
} from "@/lib/game-ranks";

interface CatchTheDropModalProps {
  open: boolean;
  onClose: () => void;
  onJumpToDrop?: (dropId: string) => void;
}

const LOCAL_HISTORY_KEY = "dd_catch_drop_history_v2";
const LOCAL_PROGRESS_KEY = "dd_catch_drop_progress_v2";
const TUTORIAL_SEEN_KEY = "dd_game_tutorial_seen_v1";
const FEEDBACK_AUTO_ADVANCE_MS = 900;

function durationForRound(index: number): number {
  return Math.max(4.7, Math.min(6.0, 6.0 - index * 0.24));
}

interface LocalScoreEntry {
  editionDate: string;
  score: number;
  totalRounds: number;
  results: boolean[];
}

interface SavedDayProgress {
  editionDate: string;
  roundIdx: number;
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
        missedDaysPenalty: 0,
        gamesPlayed: 0,
        playedToday: false,
        todayScore: null,
        todayResults: [],
      };
    }
    const todayEntry = list.find((item) => item.editionDate === editionDate);
    const { totalXp, missedDaysPenalty } = calculateNetXpAndPenalty(
      list,
      editionDate
    );
    return {
      streak: calculateStreak(
        list.map((i) => i.editionDate),
        editionDate
      ),
      totalXp,
      missedDaysPenalty,
      gamesPlayed: list.length,
      playedToday: Boolean(todayEntry),
      todayScore: todayEntry?.score ?? null,
      todayResults: todayEntry?.results ?? [],
    };
  } catch {
    return {
      streak: 0,
      totalXp: 0,
      missedDaysPenalty: 0,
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
    const next = [entry, ...filtered].slice(0, 180);
    window.localStorage.setItem(LOCAL_HISTORY_KEY, JSON.stringify(next));
  } catch {
    // Ignore storage errors
  }
  return readLocalStats(entry.editionDate);
}

function readSameDayProgress(editionDate: string): SavedDayProgress | null {
  try {
    const raw = window.localStorage.getItem(LOCAL_PROGRESS_KEY);
    if (!raw) return null;
    const parsed = JSON.parse(raw) as SavedDayProgress;
    if (parsed.editionDate !== editionDate) {
      window.localStorage.removeItem(LOCAL_PROGRESS_KEY);
      return null;
    }
    if (
      typeof parsed.roundIdx === "number" &&
      Array.isArray(parsed.results) &&
      parsed.results.length > 0
    ) {
      return parsed;
    }
    return null;
  } catch {
    return null;
  }
}

function saveSameDayProgress(progress: SavedDayProgress | null): void {
  try {
    if (!progress) {
      window.localStorage.removeItem(LOCAL_PROGRESS_KEY);
    } else {
      window.localStorage.setItem(LOCAL_PROGRESS_KEY, JSON.stringify(progress));
    }
  } catch {
    // Ignore storage errors
  }
}

function TeardropGlyph({
  state,
  size = 15,
}: {
  state: "filled" | "pending" | "missed";
  size?: number;
}) {
  const fill =
    state === "filled"
      ? "#38BDF8"
      : state === "missed"
      ? "#FB7185"
      : "rgba(148,163,184,0.28)";
  const glow =
    state === "filled"
      ? "drop-shadow(0 0 6px rgba(56,189,248,0.8))"
      : state === "missed"
      ? "drop-shadow(0 0 5px rgba(251,113,133,0.65))"
      : "none";

  return (
    <svg
      width={size}
      height={Math.round(size * 1.32)}
      viewBox="0 0 18 24"
      style={{ filter: glow }}
      aria-hidden
    >
      <path
        d="M9 1.2 C9 1.2 1.8 10.2 1.8 15.2 C1.8 19.3 5.0 22.6 9 22.6 C13.0 22.6 16.2 19.3 16.2 15.2 C16.2 10.2 9 1.2 9 1.2 Z"
        fill={fill}
        stroke={
          state === "filled"
            ? "rgba(224,242,254,0.7)"
            : "rgba(255,255,255,0.18)"
        }
        strokeWidth="0.9"
      />
      {state === "filled" && (
        <ellipse
          cx="6.4"
          cy="14.2"
          rx="1.5"
          ry="3.2"
          transform="rotate(-18 6.4 14.2)"
          fill="rgba(255,255,255,0.58)"
        />
      )}
    </svg>
  );
}

export function CatchTheDropModal({
  open,
  onClose,
  onJumpToDrop,
}: CatchTheDropModalProps) {
  const { data: gameData, isPending: gamePending } = useDailyGameQuery(open);
  const { mutateAsync: submitGameScore } = useSubmitGameScoreMutation();

  const [editionDate, setEditionDate] = useState(getTodayIstEditionDate());
  const [rounds, setRounds] = useState<GameRound[]>([]);
  const [stats, setStats] = useState<DailyGameStats>({
    streak: 0,
    totalXp: 0,
    missedDaysPenalty: 0,
    gamesPlayed: 0,
    playedToday: false,
    todayScore: null,
    todayResults: [],
  });
  const [leaderboard, setLeaderboard] = useState<LeaderboardEntry[]>([]);

  const [phase, setPhase] = useState<"intro" | "playing" | "feedback" | "summary">("intro");
  const [summaryTab, setSummaryTab] = useState<"victory" | "leaderboard" | "stories">("victory");
  const [roundIdx, setRoundIdx] = useState(0);
  const [results, setResults] = useState<boolean[]>([]);
  const [feedbackBanner, setFeedbackBanner] = useState<{
    label: string;
    tone: "catch" | "burst" | "wrong";
  } | null>(null);
  const [earnedXp, setEarnedXp] = useState(0);
  const [copiedShare, setCopiedShare] = useState(false);
  const [showTutorial, setShowTutorial] = useState(false);

  const canvasRef = useRef<HTMLCanvasElement | null>(null);
  const engineRef = useRef<CatchTheDropCanvasEngine | null>(null);
  const pillRef = useRef<HTMLDivElement | null>(null);
  const initializedOpenRef = useRef<boolean>(false);
  const autoAdvanceTimerRef = useRef<number | null>(null);

  // Latest state refs for 60fps Canvas callback without tearing down the engine
  const stateRef = useRef({
    editionDate,
    rounds,
    roundIdx,
    results,
    phase,
  });
  stateRef.current = { editionDate, rounds, roundIdx, results, phase };

  const loading = gamePending && rounds.length === 0;

  const finishGame = useCallback(
    async (finalResults: boolean[]) => {
      const currentRounds = stateRef.current.rounds;
      const currentDate = stateRef.current.editionDate;
      const score = finalResults.filter(Boolean).length;
      const totalRounds = currentRounds.length || finalResults.length || 6;
      const xp = calculateRunXp(score, totalRounds);
      saveSameDayProgress(null);
      setEarnedXp(xp);
      setSummaryTab("victory");
      setPhase("summary");
      engineRef.current?.setIdleMode(
        Math.max(0.42, 0.42 + (score / totalRounds) * 0.5)
      );

      const localUpdated = saveLocalScore({
        editionDate: currentDate,
        score,
        totalRounds,
        results: finalResults,
      });
      setStats(localUpdated);

      try {
        const saved = await submitGameScore({
          editionDate: currentDate,
          score,
          totalRounds,
          results: finalResults,
        });
        if (saved.saved && saved.stats) {
          setStats(saved.stats);
        }
        if (Array.isArray(saved.leaderboard)) {
          setLeaderboard(saved.leaderboard);
        }
      } catch {
        // Local stats already updated
      }
    },
    [submitGameScore]
  );

  const handleEngineOutcome = useCallback(
    (outcome: DropActionOutcome) => {
      const snap = stateRef.current;
      if (snap.phase !== "playing") return;
      const round = snap.rounds[snap.roundIdx];
      if (!round) return;

      const correct =
        outcome === "caught"
          ? round.is_real
          : outcome === "burst"
          ? !round.is_real
          : false;

      const updatedResults = [...snap.results, correct];
      const total = snap.rounds.length || 6;
      const correctCount = updatedResults.filter(Boolean).length;
      engineRef.current?.setFillRatio(0.2 + (correctCount / total) * 0.68);

      if (snap.roundIdx + 1 < total) {
        saveSameDayProgress({
          editionDate: snap.editionDate,
          roundIdx: snap.roundIdx + 1,
          results: updatedResults,
        });
      }

      const label =
        correct && outcome === "caught"
          ? "CAUGHT!"
          : correct && outcome === "burst"
          ? "BUSTED!"
          : round.is_real
          ? "THAT WAS REAL"
          : "THAT WAS A MYTH";
      const tone: "catch" | "burst" | "wrong" =
        correct && outcome === "caught"
          ? "catch"
          : correct && outcome === "burst"
          ? "burst"
          : "wrong";

      setResults(updatedResults);
      setFeedbackBanner({ label, tone });
      setPhase("feedback");

      if (autoAdvanceTimerRef.current !== null) {
        window.clearTimeout(autoAdvanceTimerRef.current);
      }
      const nextIdx = snap.roundIdx + 1;
      autoAdvanceTimerRef.current = window.setTimeout(() => {
        autoAdvanceTimerRef.current = null;
        if (nextIdx >= snap.rounds.length) {
          void finishGame(updatedResults);
        } else {
          setRoundIdx(nextIdx);
          setFeedbackBanner(null);
          setPhase("playing");
          engineRef.current?.setPaused(false);
          engineRef.current?.spawnDrop(durationForRound(nextIdx));
        }
      }, FEEDBACK_AUTO_ADVANCE_MS);
    },
    [finishGame]
  );

  const handleEngineOutcomeRef = useRef(handleEngineOutcome);
  handleEngineOutcomeRef.current = handleEngineOutcome;

  // Mount & run the persistent 60fps Canvas Physics Engine ONCE per modal open
  // (NEVER tear down on React state/phase re-renders!)
  useEffect(() => {
    if (!open) {
      if (autoAdvanceTimerRef.current !== null) {
        window.clearTimeout(autoAdvanceTimerRef.current);
        autoAdvanceTimerRef.current = null;
      }
      engineRef.current?.destroy();
      engineRef.current = null;
      return;
    }

    const canvas = canvasRef.current;
    if (!canvas) return;

    const engine = new CatchTheDropCanvasEngine(canvas, {
      onRoundResolved: (outcome) => handleEngineOutcomeRef.current(outcome),
      onDropMove: (pos) => {
        const pill = pillRef.current;
        if (!pill) return;
        if (!pos) {
          pill.style.opacity = "0";
          return;
        }
        const top = Math.max(70, Math.min(pos.y - 112, canvas.clientHeight * 0.58));
        pill.style.opacity = "1";
        pill.style.transform = `translate3d(0, ${top}px, 0)`;
      },
    });
    engineRef.current = engine;
    engine.start();

    const onResize = () => engine.resize();
    window.addEventListener("resize", onResize);

    return () => {
      window.removeEventListener("resize", onResize);
      if (autoAdvanceTimerRef.current !== null) {
        window.clearTimeout(autoAdvanceTimerRef.current);
        autoAdvanceTimerRef.current = null;
      }
      engine.destroy();
      engineRef.current = null;
    };
  }, [open]);

  // Hydrate game state from TanStack Query cache on open
  useEffect(() => {
    if (!open) {
      initializedOpenRef.current = false;
      return;
    }
    if (!gameData) return;

    const today = gameData.edition_date;
    const loadedRounds = gameData.rounds || [];
    setEditionDate(today);
    setRounds(loadedRounds);
    setLeaderboard(gameData.leaderboard || []);

    const local = readLocalStats(today);
    const merged: DailyGameStats =
      gameData.stats.gamesPlayed >= local.gamesPlayed ? gameData.stats : local;
    setStats(merged);

    if (initializedOpenRef.current) return;
    initializedOpenRef.current = true;

    const total = loadedRounds.length || 6;
    if (merged.playedToday && merged.todayResults.length > 0) {
      saveSameDayProgress(null);
      setResults(merged.todayResults);
      setEarnedXp(calculateRunXp(merged.todayScore ?? 0, total));
      setSummaryTab("victory");
      setPhase("summary");
      const sc = merged.todayResults.filter(Boolean).length;
      engineRef.current?.setIdleMode(0.42 + (sc / total) * 0.5);
      return;
    }

    const partial = readSameDayProgress(today);
    if (partial && partial.roundIdx < loadedRounds.length) {
      setRoundIdx(partial.roundIdx);
      setResults(partial.results);
      setPhase("intro");
      const sc = partial.results.filter(Boolean).length;
      engineRef.current?.setIdleMode(0.24 + (sc / total) * 0.56);
    } else {
      setRoundIdx(0);
      setResults([]);
      setPhase("intro");
      engineRef.current?.setIdleMode(0.3);
    }
  }, [open, gameData]);

  const startOrResumeRun = (forceFresh = false) => {
    let tutorialAlreadySeen = false;
    try {
      tutorialAlreadySeen = window.localStorage.getItem(TUTORIAL_SEEN_KEY) === "1";
    } catch {
      tutorialAlreadySeen = true;
    }

    let nextIdx = 0;
    let nextResults: boolean[] = [];
    if (!forceFresh && results.length > 0 && roundIdx < rounds.length) {
      nextIdx = roundIdx;
      nextResults = results;
    } else {
      saveSameDayProgress(null);
    }

    setRoundIdx(nextIdx);
    setResults(nextResults);
    setFeedbackBanner(null);
    setPhase("playing");
    setShowTutorial(!tutorialAlreadySeen);

    const total = rounds.length || 6;
    const correctSoFar = nextResults.filter(Boolean).length;
    engineRef.current?.setFillRatio(0.2 + (correctSoFar / total) * 0.68);
    engineRef.current?.setPaused(!tutorialAlreadySeen);
    engineRef.current?.spawnDrop(durationForRound(nextIdx));
  };

  const dismissTutorial = () => {
    try {
      window.localStorage.setItem(TUTORIAL_SEEN_KEY, "1");
    } catch {
      // Ignore storage errors
    }
    setShowTutorial(false);
    engineRef.current?.setPaused(false);
  };

  const handleCanvasPointerDown = (e: React.PointerEvent<HTMLCanvasElement>) => {
    if (phase !== "playing" || showTutorial) return;
    e.currentTarget.setPointerCapture(e.pointerId);
    const rect = e.currentTarget.getBoundingClientRect();
    engineRef.current?.handlePointerDown(e.clientX - rect.left, e.clientY - rect.top);
  };

  const handleCanvasPointerMove = (e: React.PointerEvent<HTMLCanvasElement>) => {
    if (phase !== "playing" || showTutorial) return;
    const rect = e.currentTarget.getBoundingClientRect();
    engineRef.current?.handlePointerMove(e.clientX - rect.left, e.clientY - rect.top);
  };

  const handleCanvasPointerUp = () => {
    engineRef.current?.handlePointerUp();
  };

  const rankInfo = getPlayerRank(stats.totalXp);
  const currentRound = rounds[roundIdx] ?? null;
  const correctSoFar = results.filter(Boolean).length;
  const canResumeToday =
    phase === "intro" && results.length > 0 && roundIdx < rounds.length;
  const realRounds = rounds.filter((r) => r.is_real);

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

  const renderLeaderboard = () => (
    <div className="space-y-2">
      <div className="flex items-center justify-between px-1">
        <span className="text-xs font-bold text-slate-200">
          🏆 Top 10 Global Players
        </span>
        <span className="font-mono text-[10px] text-slate-400">
          +5 XP/day · +1 Perfect · -2 Missed
        </span>
      </div>
      {leaderboard.length === 0 ? (
        <div className="rounded-2xl border border-white/10 bg-white/[0.04] p-6 text-center text-xs text-slate-400">
          Finish today&apos;s drop while signed in to claim #1 on the leaderboard!
        </div>
      ) : (
        leaderboard.map((entry, idx) => {
          const entryRank = getPlayerRank(entry.total_xp).current;
          const medal =
            idx === 0 ? "🥇" : idx === 1 ? "🥈" : idx === 2 ? "🥉" : `#${idx + 1}`;
          return (
            <div
              key={entry.user_id}
              className={`flex items-center justify-between gap-2.5 rounded-2xl border px-3 py-2.5 ${
                entry.is_me
                  ? "border-cyan-400/50 bg-cyan-500/15"
                  : "border-white/10 bg-white/[0.04]"
              }`}
            >
              <div className="flex min-w-0 items-center gap-2.5">
                <span className="w-7 text-center font-mono text-xs font-extrabold text-cyan-200">
                  {medal}
                </span>
                <div className="min-w-0">
                  <p className="truncate text-xs font-bold text-white">
                    {entry.display_name}
                    {entry.is_me && (
                      <span className="ml-1.5 rounded-full bg-cyan-400/20 px-1.5 py-0.5 text-[9px] text-cyan-200">
                        You
                      </span>
                    )}
                  </p>
                  <p className="text-[10.5px] text-slate-400">
                    {entryRank.emoji} {entryRank.name} · 🔥 {entry.streak}d
                  </p>
                </div>
              </div>
              <span className="shrink-0 rounded-full border border-sky-400/30 bg-sky-500/15 px-2.5 py-1 font-mono text-[11px] font-bold text-sky-200">
                {entry.total_xp} XP
              </span>
            </div>
          );
        })
      )}
    </div>
  );

  return (
    <div
      className="fixed inset-0 z-50 flex h-dvh w-screen flex-col overflow-hidden bg-gradient-to-b from-[#061021] via-[#0A172E] to-[#050C1B] text-white"
      role="dialog"
      aria-modal="true"
      aria-label="Daily Drop — Catch the Drop Fullscreen Game"
    >
      {/* 1. FULL-SCREEN PERSISTENT 60FPS CANVAS PHYSICS LAYER (Fixed Bottom Crystal Glass + Falling Drop + Hydro Ripple) */}
      <canvas
        ref={canvasRef}
        onPointerDown={handleCanvasPointerDown}
        onPointerMove={handleCanvasPointerMove}
        onPointerUp={handleCanvasPointerUp}
        onPointerCancel={handleCanvasPointerUp}
        className="absolute inset-0 z-10 h-full w-full touch-none select-none"
      />

      {/* Centered responsive play column — pointer-events-none so swipes hit the full-screen canvas! */}
      <div
        className="pointer-events-none relative z-20 mx-auto flex h-full w-full max-w-[460px] flex-col"
        style={{
          paddingTop: "env(safe-area-inset-top, 0px)",
          paddingBottom: "env(safe-area-inset-bottom, 0px)",
        }}
      >
        {/* 2. FLOATING HEADLINE PILL SYNCED TO FALLING DROPLET (Zero bottom buttons during play!) */}
        {phase === "playing" && currentRound && (
          <div
            ref={pillRef}
            className="pointer-events-none absolute inset-x-4 top-0 z-20 will-change-transform"
            style={{ transform: "translate3d(0, 74px, 0)" }}
          >
            <div className="mx-auto max-w-[350px] rounded-2xl border border-sky-400/35 bg-[#0F1F3D]/80 px-4 py-2.5 text-center shadow-[0_10px_28px_rgba(0,0,0,0.45)] backdrop-blur-xl">
              <p className="text-[9.5px] font-extrabold uppercase tracking-wider text-sky-300">
                Drop {roundIdx + 1} / {rounds.length} · {currentRound.source_tag}
              </p>
              <p className="mt-1 text-[13.5px] font-bold leading-snug text-white">
                {currentRound.claim}
              </p>
            </div>
          </div>
        )}

        {/* 3. MINIMAL PUNCHY FLASH FEEDBACK (NO explanation wall mid-game!) */}
        {phase === "feedback" && feedbackBanner && (
          <div className="pointer-events-none absolute inset-0 z-20 flex items-center justify-center pb-28">
            <p
              className={`animate-dd-game-flash text-center text-3xl font-black tracking-tight ${
                feedbackBanner.tone === "catch"
                  ? "text-cyan-300 drop-shadow-[0_0_22px_rgba(56,189,248,0.9)]"
                  : feedbackBanner.tone === "burst"
                  ? "text-white drop-shadow-[0_0_22px_rgba(244,114,182,0.95)]"
                  : "text-rose-300 drop-shadow-[0_0_18px_rgba(251,113,133,0.8)]"
              }`}
            >
              {feedbackBanner.label}
            </p>
          </div>
        )}

        {/* 4. VIDEO-MATCHED FROSTED GLASS TOP HUD BAR */}
        <div className="pointer-events-auto relative z-30 flex items-center justify-between gap-2 px-3.5 pt-3.5">
          <div className="flex flex-1 items-center justify-between gap-2 rounded-2xl border border-white/15 bg-white/[0.08] px-3 py-2 backdrop-blur-xl">
            <div className="flex items-center gap-1 rounded-full bg-white/10 px-2 py-0.5">
              <Flame className="h-3.5 w-3.5 fill-amber-400 text-amber-400 drop-shadow-[0_0_6px_rgba(251,191,36,0.7)]" />
              <span className="font-mono text-xs font-extrabold text-white">
                {stats.streak}
              </span>
            </div>

            <div className="flex items-center gap-1">
              {(rounds.length > 0 ? rounds : Array.from({ length: 6 })).map(
                (_, i) => {
                  const pipState =
                    i < results.length
                      ? results[i]
                        ? "filled"
                        : "missed"
                      : "pending";
                  return <TeardropGlyph key={i} state={pipState} size={13} />;
                }
              )}
            </div>

            <span className="truncate text-xs font-bold text-slate-100">
              {rankInfo.current.name}
            </span>
          </div>

          <button
            type="button"
            onClick={onClose}
            aria-label="Close Catch the Drop"
            className="flex h-9 w-9 shrink-0 items-center justify-center rounded-full border border-white/15 bg-white/[0.08] text-slate-200 backdrop-blur-xl transition hover:bg-white/15 active:scale-95"
          >
            <X className="h-4 w-4" />
          </button>
        </div>

        {/* 5. OVERLAYS ABOVE THE PERMANENTLY FIXED BOTTOM CRYSTAL GLASS */}
        {loading ? (
          <div className="relative z-20 flex flex-1 flex-col items-center justify-center pb-28 text-center">
            <Loader2 className="h-7 w-7 animate-spin text-sky-400" />
            <p className="mt-3 text-xs font-semibold text-slate-300">
              Distilling today&apos;s droplets...
            </p>
          </div>
        ) : rounds.length === 0 ? (
          <div className="relative z-20 flex flex-1 flex-col items-center justify-center px-6 pb-28 text-center">
            <p className="text-sm font-bold">
              Today&apos;s drops aren&apos;t ready yet.
            </p>
            <p className="mt-1 text-xs text-slate-400">
              Check back right after today&apos;s stories publish!
            </p>
          </div>
        ) : phase === "intro" ? (
          <div className="pointer-events-auto relative z-20 flex flex-1 flex-col gap-3 overflow-y-auto px-4 pb-36 pt-3 no-scrollbar">
            <div className="flex items-center justify-center gap-1.5">
              <button
                type="button"
                onClick={() => setSummaryTab("victory")}
                className={`rounded-full px-3.5 py-1 text-xs font-bold transition ${
                  summaryTab !== "leaderboard"
                    ? "bg-white/15 text-white"
                    : "text-slate-400 hover:text-slate-200"
                }`}
              >
                💧 Play
              </button>
              <button
                type="button"
                onClick={() => setSummaryTab("leaderboard")}
                className={`inline-flex items-center gap-1 rounded-full px-3.5 py-1 text-xs font-bold transition ${
                  summaryTab === "leaderboard"
                    ? "bg-white/15 text-white"
                    : "text-slate-400 hover:text-slate-200"
                }`}
              >
                <Trophy className="h-3.5 w-3.5 text-amber-400" />
                Top 10
              </button>
              <button
                type="button"
                onClick={() => {
                  engineRef.current?.setPaused(true);
                  setShowTutorial(true);
                }}
                className="inline-flex items-center gap-1 rounded-full px-3 py-1 text-xs font-bold text-sky-200 transition hover:bg-white/10"
              >
                <HelpCircle className="h-3.5 w-3.5" />
                Guide
              </button>
            </div>

            {summaryTab === "leaderboard" ? (
              <div className="rounded-[24px] border border-white/15 bg-[#0E1E3A]/80 p-4 backdrop-blur-xl">
                {renderLeaderboard()}
              </div>
            ) : (
              <>
                <div className="rounded-[26px] border border-white/15 bg-[#0E1E3A]/75 p-5 text-center backdrop-blur-xl">
                  <h2 className="text-xl font-extrabold tracking-tight">
                    Catch the Drop
                  </h2>
                  <p className="mt-1.5 text-xs leading-relaxed text-slate-300">
                    <strong>Pull Down ↓</strong> into the glass for{" "}
                    <span className="text-emerald-300">Real News</span> ·{" "}
                    <strong>Swipe Across ↔</strong> to pop{" "}
                    <span className="text-sky-300">Fake Drops</span>
                  </p>
                  <div className="mt-3 flex flex-wrap items-center justify-center gap-1.5 text-[10.5px] font-semibold">
                    <span className="rounded-full border border-emerald-400/30 bg-emerald-500/15 px-2.5 py-0.5 text-emerald-200">
                      +5 XP Daily
                    </span>
                    <span className="rounded-full border border-sky-400/30 bg-sky-500/15 px-2.5 py-0.5 text-sky-200">
                      +1 XP All Correct
                    </span>
                    <span className="rounded-full border border-rose-400/30 bg-rose-500/15 px-2.5 py-0.5 text-rose-200">
                      -2 XP Missed Day
                    </span>
                  </div>

                  {/* Single-Track Rank Bar */}
                  <div className="mt-4">
                    <div className="flex items-center justify-between text-[11px] font-bold text-slate-200">
                      <span>
                        {rankInfo.current.emoji} {rankInfo.current.name} (
                        {stats.totalXp} XP)
                      </span>
                      <span className="text-slate-400">
                        {rankInfo.next
                          ? `${rankInfo.xpToNext} XP → ${rankInfo.next.name}`
                          : "🌀 Max Rank"}
                      </span>
                    </div>
                    <div className="relative mt-2 h-2 w-full rounded-full bg-white/15">
                      <div
                        className="h-full rounded-full bg-gradient-to-r from-sky-400 via-cyan-300 to-white shadow-[0_0_12px_rgba(56,189,248,0.8)] transition-all duration-500"
                        style={{ width: `${rankInfo.overallProgressPct}%` }}
                      />
                    </div>
                    <div className="mt-2 flex items-center justify-between text-[9.5px] font-medium text-slate-400">
                      {DROP_RANK_TIERS.map((tier) => (
                        <span
                          key={tier.id}
                          className={
                            tier.id === rankInfo.current.id
                              ? "font-bold text-cyan-200"
                              : ""
                          }
                        >
                          {tier.name}
                        </span>
                      ))}
                    </div>
                  </div>
                </div>

                <button
                  type="button"
                  onClick={() => startOrResumeRun(false)}
                  className="w-full rounded-full bg-gradient-to-r from-emerald-400 via-teal-400 to-cyan-400 py-3.5 text-sm font-extrabold text-slate-950 shadow-[0_8px_28px_rgba(52,211,153,0.4)] transition hover:brightness-110 active:scale-[0.98]"
                >
                  {canResumeToday
                    ? `Resume Drop ${roundIdx + 1} / ${rounds.length}`
                    : `Play Today's ${rounds.length} Drops`}
                </button>
              </>
            )}
          </div>
        ) : phase === "summary" ? (
          <div className="pointer-events-auto relative z-20 flex flex-1 flex-col gap-3 overflow-y-auto px-4 pb-36 pt-2 no-scrollbar">
            <div className="text-center">
              <h2 className="text-2xl font-extrabold tracking-tight text-white">
                {correctSoFar === (rounds.length || results.length)
                  ? "Victory"
                  : "Daily Complete"}
              </h2>
              <div className="mt-2 inline-flex rounded-full border border-white/15 bg-white/[0.06] p-0.5 text-[11px] font-bold">
                <button
                  type="button"
                  onClick={() => setSummaryTab("victory")}
                  className={`rounded-full px-3 py-1 transition ${
                    summaryTab === "victory"
                      ? "bg-white/15 text-white"
                      : "text-slate-400"
                  }`}
                >
                  Score
                </button>
                <button
                  type="button"
                  onClick={() => setSummaryTab("leaderboard")}
                  className={`inline-flex items-center gap-1 rounded-full px-3 py-1 transition ${
                    summaryTab === "leaderboard"
                      ? "bg-white/15 text-white"
                      : "text-slate-400"
                  }`}
                >
                  <Trophy className="h-3 w-3 text-amber-400" />
                  Top 10
                </button>
                <button
                  type="button"
                  onClick={() => setSummaryTab("stories")}
                  className={`inline-flex items-center gap-1 rounded-full px-3 py-1 transition ${
                    summaryTab === "stories"
                      ? "bg-white/15 text-white"
                      : "text-slate-400"
                  }`}
                >
                  <BookOpen className="h-3 w-3 text-sky-300" />
                  Real News
                </button>
              </div>
            </div>

            {summaryTab === "victory" ? (
              <div className="rounded-[26px] border border-white/20 bg-[#0E1E3A]/80 p-5 text-center shadow-[0_12px_40px_rgba(0,0,0,0.4)] backdrop-blur-2xl">
                <div className="flex items-center justify-center gap-2">
                  {results.map((ok, i) => (
                    <TeardropGlyph
                      key={i}
                      state={ok ? "filled" : "missed"}
                      size={20}
                    />
                  ))}
                </div>

                <p className="mt-2 text-2xl font-black tracking-tight text-white">
                  {correctSoFar}/{rounds.length || results.length}
                </p>
                <p className="mt-1 text-xs font-semibold text-cyan-200">
                  +{earnedXp} XP earned{" "}
                  {earnedXp > 5 ? "(+5 daily · +1 perfect)" : "(+5 daily)"}
                </p>

                <div className="mt-4">
                  <div className="relative h-2 w-full rounded-full bg-white/15">
                    <div
                      className="relative h-full rounded-full bg-gradient-to-r from-sky-400 via-cyan-300 to-white shadow-[0_0_12px_rgba(56,189,248,0.85)] transition-all duration-700"
                      style={{ width: `${rankInfo.overallProgressPct}%` }}
                    >
                      <span className="absolute -right-1.5 top-1/2 h-3.5 w-3.5 -translate-y-1/2 rounded-full bg-white shadow-[0_0_10px_#fff]" />
                    </div>
                  </div>
                  <div className="mt-2 flex items-center justify-between text-[9.5px] font-semibold text-slate-400">
                    {DROP_RANK_TIERS.map((tier) => (
                      <span
                        key={tier.id}
                        className={
                          tier.id === rankInfo.current.id
                            ? "font-extrabold text-white"
                            : ""
                        }
                      >
                        {tier.name}
                      </span>
                    ))}
                  </div>
                  <p className="mt-1.5 font-mono text-[10px] text-slate-300">
                    {rankInfo.current.emoji} {rankInfo.current.name} ·{" "}
                    {stats.totalXp} XP
                    {rankInfo.next
                      ? ` · ${rankInfo.xpToNext} XP to ${rankInfo.next.name}`
                      : " · Max Rank!"}
                  </p>
                </div>

                <div className="mt-4 flex items-center justify-center gap-2">
                  <button
                    type="button"
                    onClick={() => void handleShareScore()}
                    className="inline-flex items-center justify-center gap-1.5 rounded-full border border-white/25 bg-white/15 px-5 py-2.5 text-xs font-bold text-white backdrop-blur-md transition hover:bg-white/25 active:scale-95"
                  >
                    {copiedShare ? (
                      <>
                        <Check className="h-3.5 w-3.5 text-emerald-300" />
                        Copied!
                      </>
                    ) : (
                      <>
                        <Share2 className="h-3.5 w-3.5" />
                        Share Score
                      </>
                    )}
                  </button>
                  <button
                    type="button"
                    onClick={() => startOrResumeRun(true)}
                    className="rounded-full border border-white/15 bg-white/[0.05] px-4 py-2.5 text-xs font-semibold text-slate-300 transition hover:bg-white/10"
                  >
                    Replay
                  </button>
                </div>

                {realRounds.length > 0 && (
                  <button
                    type="button"
                    onClick={() => setSummaryTab("stories")}
                    className="mt-3 inline-flex w-full items-center justify-center gap-1.5 rounded-2xl border border-sky-400/35 bg-sky-500/15 px-4 py-2.5 text-xs font-bold text-sky-200 transition hover:bg-sky-500/25"
                  >
                    <BookOpen className="h-3.5 w-3.5" />
                    <span>Read Today&apos;s {realRounds.length} Real Stories</span>
                    <ArrowRight className="h-3.5 w-3.5" />
                  </button>
                )}
              </div>
            ) : summaryTab === "leaderboard" ? (
              <div className="rounded-[24px] border border-white/15 bg-[#0E1E3A]/80 p-4 backdrop-blur-xl">
                {renderLeaderboard()}
              </div>
            ) : (
              <div className="space-y-2.5 rounded-[24px] border border-white/15 bg-[#0E1E3A]/80 p-4 backdrop-blur-xl">
                <p className="text-xs font-bold text-sky-200">
                  📰 Today&apos;s Real Stories — Tap to Read Full Brief
                </p>
                {realRounds.map((r) => (
                  <div
                    key={r.id}
                    className="flex items-center justify-between gap-3 rounded-2xl border border-sky-400/20 bg-white/[0.06] p-3 text-left"
                  >
                    <div className="min-w-0 flex-1">
                      <span className="inline-block rounded-full bg-emerald-500/20 px-2 py-0.5 text-[9.5px] font-extrabold tracking-wide text-emerald-300">
                        REAL · {r.source_tag}
                      </span>
                      <p className="mt-1 text-xs font-bold leading-snug text-white">
                        {r.claim}
                      </p>
                    </div>
                    {r.drop_id ? (
                      onJumpToDrop ? (
                        <button
                          type="button"
                          onClick={() => {
                            onJumpToDrop(r.drop_id!);
                            onClose();
                          }}
                          className="inline-flex shrink-0 items-center gap-1 rounded-full bg-gradient-to-r from-sky-400 to-cyan-400 px-3 py-1.5 text-[11px] font-extrabold text-slate-950"
                        >
                          <span>Read</span>
                          <ArrowRight className="h-3 w-3" />
                        </button>
                      ) : (
                        <Link
                          href={`/drop/${r.drop_id}`}
                          onClick={onClose}
                          className="inline-flex shrink-0 items-center gap-1 rounded-full bg-gradient-to-r from-sky-400 to-cyan-400 px-3 py-1.5 text-[11px] font-extrabold text-slate-950"
                        >
                          <span>Read</span>
                          <ArrowRight className="h-3 w-3" />
                        </Link>
                      )
                    ) : (
                      <button
                        type="button"
                        onClick={onClose}
                        className="inline-flex shrink-0 items-center gap-1 rounded-full border border-sky-400/35 bg-sky-500/15 px-3 py-1.5 text-[11px] font-bold text-sky-200"
                      >
                        <span>Home</span>
                        <ArrowRight className="h-3 w-3" />
                      </button>
                    )}
                  </div>
                ))}
              </div>
            )}
          </div>
        ) : null}

        {/* 6. DAILY DROP INTERACTIVE GESTURE TUTORIAL OVERLAY */}
        {showTutorial && (
          <div className="pointer-events-auto absolute inset-0 z-40 flex flex-col justify-between bg-[#050C1B]/95 p-5 backdrop-blur-xl">
            <div className="flex items-center justify-between">
              <span className="text-[11px] font-extrabold uppercase tracking-wider text-sky-300">
                Daily Drop · Catch the Drop
              </span>
              <button
                type="button"
                onClick={dismissTutorial}
                aria-label="Close tutorial"
                className="flex h-8 w-8 items-center justify-center rounded-full bg-white/10 text-slate-200"
              >
                <X className="h-4 w-4" />
              </button>
            </div>

            <div className="space-y-3">
              <h3 className="text-center text-xl font-black text-white">
                Pull Real Drops In. Pop Fake Drops Away.
              </h3>

              <div className="rounded-2xl border border-emerald-400/35 bg-emerald-500/10 p-3.5">
                <div className="flex items-center gap-3">
                  <span className="flex h-10 w-10 shrink-0 items-center justify-center rounded-xl bg-emerald-400/20 text-emerald-300">
                    <ArrowDown className="h-5 w-5 stroke-[2.6]" />
                  </span>
                  <div>
                    <p className="text-xs font-extrabold text-emerald-200">
                      Pull Down into Glass → Catch
                    </p>
                    <p className="mt-0.5 text-[11.5px] leading-relaxed text-slate-300">
                      Real news? Pull the falling droplet straight down into the
                      fixed crystal glass!
                    </p>
                  </div>
                </div>
              </div>

              <div className="rounded-2xl border border-sky-400/35 bg-sky-500/10 p-3.5">
                <div className="flex items-center gap-3">
                  <span className="flex h-10 w-10 shrink-0 items-center justify-center rounded-xl bg-sky-400/20 text-sky-300">
                    <Waves className="h-5 w-5 stroke-[2.4]" />
                  </span>
                  <div>
                    <p className="text-xs font-extrabold text-sky-200">
                      Swipe Across Drop → Pop &amp; Burst
                    </p>
                    <p className="mt-0.5 text-[11.5px] leading-relaxed text-slate-300">
                      Fake myth? Swipe cleanly across the falling drop to pop it
                      into a sparkling water-mist ripple!
                    </p>
                  </div>
                </div>
              </div>

              <div className="rounded-2xl border border-amber-400/35 bg-amber-500/10 p-3.5">
                <div className="flex items-center gap-3">
                  <span className="flex h-10 w-10 shrink-0 items-center justify-center rounded-xl bg-amber-400/20 text-amber-300">
                    <Timer className="h-5 w-5 stroke-[2.4]" />
                  </span>
                  <div>
                    <p className="text-xs font-extrabold text-amber-200">
                      Beat the Drop Speed
                    </p>
                    <p className="mt-0.5 text-[11.5px] leading-relaxed text-slate-300">
                      Each drop falls faster than the last — if it hits the
                      glass untouched, you miss it!
                    </p>
                  </div>
                </div>
              </div>
            </div>

            <button
              type="button"
              onClick={dismissTutorial}
              className="w-full rounded-full bg-gradient-to-r from-emerald-400 via-teal-400 to-cyan-400 py-3.5 text-sm font-extrabold text-slate-950 shadow-[0_8px_28px_rgba(52,211,153,0.4)] transition hover:brightness-110 active:scale-[0.98]"
            >
              Got it — Let&apos;s Play!
            </button>
          </div>
        )}
      </div>
    </div>
  );
}
