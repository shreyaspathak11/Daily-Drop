"use client";

import { useCallback, useEffect, useRef, useState, type CSSProperties } from "react";
import Link from "next/link";
import {
  ArrowDown,
  ArrowLeftRight,
  ArrowRight,
  BookOpen,
  Check,
  Flame,
  HelpCircle,
  Loader2,
  Share2,
  Trophy,
  X,
} from "lucide-react";

import {
  useDailyGameQuery,
  useSubmitGameScoreMutation,
} from "@/hooks/use-daily-queries";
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
const DROP_DURATION_MS = 10_500;
const FEEDBACK_AUTO_ADVANCE_MS = 900;
const SWIPE_BURST_THRESHOLD_PX = 54;
const PULL_CATCH_THRESHOLD_PX = 46;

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

const AMBIENT_BUBBLES = [
  { left: "12%", size: 7, delay: "0s", dur: "7.5s" },
  { left: "24%", size: 5, delay: "1.4s", dur: "6.4s" },
  { left: "36%", size: 9, delay: "2.8s", dur: "8.2s" },
  { left: "51%", size: 6, delay: "0.6s", dur: "7.0s" },
  { left: "66%", size: 8, delay: "3.3s", dur: "8.6s" },
  { left: "78%", size: 5, delay: "1.9s", dur: "6.8s" },
  { left: "88%", size: 7, delay: "4.1s", dur: "7.9s" },
  { left: "18%", size: 4, delay: "4.6s", dur: "6.2s" },
  { left: "44%", size: 10, delay: "2.1s", dur: "9.0s" },
  { left: "72%", size: 6, delay: "0.9s", dur: "7.2s" },
  { left: "30%", size: 5, delay: "5.2s", dur: "6.9s" },
  { left: "59%", size: 8, delay: "3.8s", dur: "8.1s" },
];

const STARBURST_RAYS = Array.from({ length: 16 }, (_, i) => ({
  deg: `${i * 22.5}deg`,
  color: i % 3 === 0 ? "#F472B6" : i % 3 === 1 ? "#C084FC" : "#FDE68A",
  delay: `${(i % 4) * 20}ms`,
}));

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

/** Glossy teardrop icon matching the video HUD & Victory screen */
function TeardropGlyph({
  state,
  size = 18,
}: {
  state: "filled" | "missed" | "pending";
  size?: number;
}) {
  const gradId = `dd-drop-${state}-${size}`;
  return (
    <svg
      width={size}
      height={Math.round(size * 1.25)}
      viewBox="0 0 24 30"
      aria-hidden
      className={
        state === "filled"
          ? "drop-shadow-[0_0_8px_rgba(56,189,248,0.85)]"
          : ""
      }
    >
      <defs>
        <linearGradient id={gradId} x1="20%" y1="10%" x2="80%" y2="95%">
          {state === "filled" ? (
            <>
              <stop offset="0%" stopColor="#BAE6FD" />
              <stop offset="48%" stopColor="#38BDF8" />
              <stop offset="100%" stopColor="#0284C7" />
            </>
          ) : state === "missed" ? (
            <>
              <stop offset="0%" stopColor="#FDA4AF" stopOpacity="0.85" />
              <stop offset="100%" stopColor="#E11D48" stopOpacity="0.65" />
            </>
          ) : (
            <>
              <stop offset="0%" stopColor="#94A3B8" stopOpacity="0.32" />
              <stop offset="100%" stopColor="#475569" stopOpacity="0.22" />
            </>
          )}
        </linearGradient>
      </defs>
      <path
        d="M12 2 C12 2 3 13.5 3 19.8 C3 24.9 7 28.5 12 28.5 C17 28.5 21 24.9 21 19.8 C21 13.5 12 2 12 2 Z"
        fill={`url(#${gradId})`}
      />
      <ellipse
        cx="9"
        cy="18.2"
        rx="1.8"
        ry="3.6"
        transform="rotate(-16 9 18.2)"
        fill="rgba(255,255,255,0.52)"
      />
    </svg>
  );
}

/** Curved translucent crystal glass with animated sloshing luminous cyan water */
function CrystalGlass({
  fillRatio,
  splashing,
  radiant,
}: {
  fillRatio: number;
  splashing: boolean;
  radiant?: boolean;
}) {
  // SVG coordinate Y for liquid surface inside glass interior (glass inner y: 20..120)
  const clamped = Math.max(0.18, Math.min(0.92, fillRatio));
  const surfaceY = 118 - clamped * 86;

  return (
    <div className="relative mx-auto flex h-[150px] w-[190px] items-end justify-center">
      {/* Liquid Crown Splash on Catch */}
      {splashing && (
        <svg
          viewBox="0 0 180 95"
          aria-hidden
          className="animate-dd-game-crown pointer-events-none absolute -top-9 left-1/2 z-30 h-[92px] w-[176px] -translate-x-1/2"
        >
          <defs>
            <linearGradient id="ddCrownGrad" x1="0%" y1="0%" x2="0%" y2="100%">
              <stop offset="0%" stopColor="#E0F2FE" />
              <stop offset="55%" stopColor="#38BDF8" stopOpacity="0.92" />
              <stop offset="100%" stopColor="#0284C7" stopOpacity="0.4" />
            </linearGradient>
          </defs>
          <path
            d="M32 82 C44 58 34 32 48 22 C54 42 66 56 76 34 C82 18 90 12 94 34 C102 56 116 42 128 20 C140 32 134 58 148 82 C122 68 58 68 32 82 Z"
            fill="url(#ddCrownGrad)"
          />
          <circle cx="42" cy="14" r="3.5" fill="#BAE6FD" />
          <circle cx="74" cy="10" r="2.8" fill="#E0F2FE" />
          <circle cx="110" cy="8" r="3.2" fill="#7DD3FC" />
          <circle cx="138" cy="16" r="3" fill="#BAE6FD" />
          <circle cx="24" cy="36" r="2.5" fill="#7DD3FC" />
          <circle cx="156" cy="34" r="2.5" fill="#7DD3FC" />
        </svg>
      )}

      {/* Soft luminous glow under the glass */}
      <div
        aria-hidden
        className={`pointer-events-none absolute bottom-1 h-8 w-36 rounded-full blur-xl transition-all duration-700 ${
          radiant
            ? "bg-cyan-300/65"
            : "bg-sky-400/35"
        }`}
      />

      <svg
        viewBox="0 0 180 144"
        className="relative z-10 h-[142px] w-[180px] overflow-visible"
        aria-hidden
      >
        <defs>
          <clipPath id="ddGlassInnerClip">
            <path d="M26 16 L154 16 C158 58 158 98 142 120 C134 130 116 132 90 132 C64 132 46 130 38 120 C22 98 22 58 26 16 Z" />
          </clipPath>
          <linearGradient id="ddLiquidBody" x1="0%" y1="0%" x2="0%" y2="100%">
            <stop offset="0%" stopColor={radiant ? "#67E8F9" : "#38BDF8"} stopOpacity="0.92" />
            <stop offset="55%" stopColor={radiant ? "#22D3EE" : "#0EA5E9"} stopOpacity="0.82" />
            <stop offset="100%" stopColor="#1D4ED8" stopOpacity="0.72" />
          </linearGradient>
          <linearGradient id="ddGlassRim" x1="0%" y1="0%" x2="100%" y2="0%">
            <stop offset="0%" stopColor="rgba(255,255,255,0.55)" />
            <stop offset="20%" stopColor="rgba(255,255,255,0.16)" />
            <stop offset="80%" stopColor="rgba(255,255,255,0.14)" />
            <stop offset="100%" stopColor="rgba(255,255,255,0.52)" />
          </linearGradient>
        </defs>

        {/* Subtle frosted back wall of glass */}
        <path
          d="M22 14 L158 14 C162 58 162 102 145 124 C136 135 117 137 90 137 C63 137 44 135 35 124 C18 102 18 58 22 14 Z"
          fill="rgba(255,255,255,0.04)"
          stroke="url(#ddGlassRim)"
          strokeWidth="2.2"
        />

        {/* Animated Sloshing Luminous Liquid clipped to Glass Interior */}
        <g clipPath="url(#ddGlassInnerClip)">
          <g
            style={{
              transform: `translateY(${surfaceY}px)`,
              transition: "transform 520ms cubic-bezier(0.22, 1, 0.36, 1)",
            }}
          >
            <g className="animate-dd-game-wave">
              <path
                d="M0 6 Q 45 -3 90 6 T 180 6 T 270 6 T 360 6 L 360 150 L 0 150 Z"
                fill="url(#ddLiquidBody)"
              />
              <path
                d="M0 6 Q 45 -3 90 6 T 180 6 T 270 6 T 360 6"
                fill="none"
                stroke="#E0F2FE"
                strokeWidth="2.2"
                strokeOpacity="0.85"
              />
            </g>
            {/* Subtle glowing bubbles inside liquid */}
            <circle cx="62" cy="34" r="2.6" fill="rgba(224,242,254,0.55)" />
            <circle cx="114" cy="24" r="2.0" fill="rgba(224,242,254,0.5)" />
            <circle cx="88" cy="48" r="3.2" fill="rgba(224,242,254,0.4)" />
          </g>
        </g>

        {/* Glass Rim Oval & Specular Vertical Highlights */}
        <ellipse
          cx="90"
          cy="14"
          rx="68"
          ry="4.2"
          fill="rgba(255,255,255,0.05)"
          stroke="rgba(255,255,255,0.34)"
          strokeWidth="1.2"
        />
        <path
          d="M32 24 C29 58 30 92 41 114"
          fill="none"
          stroke="rgba(255,255,255,0.42)"
          strokeWidth="3.5"
          strokeLinecap="round"
        />
        <path
          d="M148 24 C151 58 150 92 139 114"
          fill="none"
          stroke="rgba(255,255,255,0.28)"
          strokeWidth="2.5"
          strokeLinecap="round"
        />
        {/* Thick glass bottom reflection */}
        <path
          d="M46 126 C64 134 116 134 134 126"
          fill="none"
          stroke="rgba(186,230,253,0.55)"
          strokeWidth="2.4"
          strokeLinecap="round"
        />
      </svg>
    </div>
  );
}

export function CatchTheDropModal({
  open,
  onClose,
  onJumpToDrop,
}: CatchTheDropModalProps) {
  const { data: gameData, isPending: gamePending } = useDailyGameQuery(open);
  const submitScoreMutation = useSubmitGameScoreMutation();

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
  const [dropProgress, setDropProgress] = useState(0);
  const [splashKey, setSplashKey] = useState(0);
  const [burstEffect, setBurstEffect] = useState<"none" | "catch" | "pop" | "miss">("none");
  const [lastOutcome, setLastOutcome] = useState<{
    correct: boolean;
    action: "catch" | "pop" | "timeout";
    round: GameRound;
  } | null>(null);
  const [earnedXp, setEarnedXp] = useState(0);
  const [copiedShare, setCopiedShare] = useState(false);
  const [showTutorial, setShowTutorial] = useState(false);
  const [dragOffset, setDragOffset] = useState<{ x: number; y: number }>({
    x: 0,
    y: 0,
  });

  const rafRef = useRef<number | null>(null);
  const roundStartRef = useRef<number>(0);
  const initializedOpenRef = useRef<boolean>(false);
  const pointerStartRef = useRef<{ x: number; y: number } | null>(null);
  const autoAdvanceTimerRef = useRef<number | null>(null);

  const loading = gamePending && rounds.length === 0;

  const stopFallLoop = useCallback(() => {
    if (rafRef.current !== null) {
      cancelAnimationFrame(rafRef.current);
      rafRef.current = null;
    }
    if (autoAdvanceTimerRef.current !== null) {
      window.clearTimeout(autoAdvanceTimerRef.current);
      autoAdvanceTimerRef.current = null;
    }
  }, []);

  useEffect(() => {
    if (!open) {
      initializedOpenRef.current = false;
      stopFallLoop();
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

    if (merged.playedToday && merged.todayResults.length > 0) {
      saveSameDayProgress(null);
      setResults(merged.todayResults);
      setEarnedXp(
        calculateRunXp(merged.todayScore ?? 0, loadedRounds.length || 6)
      );
      setSummaryTab("victory");
      setPhase("summary");
      return;
    }

    // Same-day resume check: if user left mid-game today, restore exact position!
    const partial = readSameDayProgress(today);
    if (partial && partial.roundIdx < loadedRounds.length) {
      setRoundIdx(partial.roundIdx);
      setResults(partial.results);
      setPhase("intro");
    } else {
      setRoundIdx(0);
      setResults([]);
      setPhase("intro");
    }
  }, [open, gameData, stopFallLoop]);

  const finishGame = useCallback(
    async (finalResults: boolean[]) => {
      const score = finalResults.filter(Boolean).length;
      const totalRounds = rounds.length || finalResults.length || 6;
      const xp = calculateRunXp(score, totalRounds);
      saveSameDayProgress(null);
      setEarnedXp(xp);
      setSummaryTab("victory");
      setPhase("summary");

      const localUpdated = saveLocalScore({
        editionDate,
        score,
        totalRounds,
        results: finalResults,
      });
      setStats(localUpdated);

      try {
        const saved = await submitScoreMutation.mutateAsync({
          editionDate,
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
    [editionDate, rounds.length, submitScoreMutation]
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

      const updatedResults = [...results, correct];
      setResults(updatedResults);
      setLastOutcome({ correct, action, round });

      // Persist mid-game progress for same-day resume
      if (roundIdx + 1 < rounds.length) {
        saveSameDayProgress({
          editionDate,
          roundIdx: roundIdx + 1,
          results: updatedResults,
        });
      }

      if (correct && action === "catch") {
        setBurstEffect("catch");
        setSplashKey((k) => k + 1);
      } else if (correct && action === "pop") {
        setBurstEffect("pop");
        setSplashKey((k) => k + 1);
      } else {
        setBurstEffect("miss");
      }
      setDragOffset({ x: 0, y: 0 });
      pointerStartRef.current = null;
      setPhase("feedback");

      // Auto-advance to the next drop cleanly after brief flash — no explanation wall mid-game!
      const nextIdx = roundIdx + 1;
      autoAdvanceTimerRef.current = window.setTimeout(() => {
        autoAdvanceTimerRef.current = null;
        if (nextIdx >= rounds.length) {
          void finishGame(updatedResults);
        } else {
          setRoundIdx(nextIdx);
          setLastOutcome(null);
          setBurstEffect("none");
          setPhase("playing");
        }
      }, FEEDBACK_AUTO_ADVANCE_MS);
    },
    [editionDate, finishGame, results, roundIdx, rounds, stopFallLoop]
  );

  // Smooth 60fps falling droplet animation
  useEffect(() => {
    if (!open || phase !== "playing" || showTutorial) {
      if (rafRef.current !== null) {
        cancelAnimationFrame(rafRef.current);
        rafRef.current = null;
      }
      return;
    }

    setDropProgress(0);
    setBurstEffect("none");
    setDragOffset({ x: 0, y: 0 });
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
    return () => {
      if (rafRef.current !== null) {
        cancelAnimationFrame(rafRef.current);
        rafRef.current = null;
      }
    };
  }, [open, phase, roundIdx, showTutorial, handleAnswer]);

  const beginPlaying = useCallback(() => {
    setLastOutcome(null);
    setBurstEffect("none");
    setDragOffset({ x: 0, y: 0 });
    setPhase("playing");
  }, []);

  const startOrResumeRun = () => {
    let tutorialAlreadySeen = false;
    try {
      tutorialAlreadySeen = window.localStorage.getItem(TUTORIAL_SEEN_KEY) === "1";
    } catch {
      tutorialAlreadySeen = true;
    }

    if (!(results.length > 0 && roundIdx < rounds.length)) {
      setRoundIdx(0);
      setResults([]);
      setDropProgress(0);
    }

    if (!tutorialAlreadySeen) {
      setShowTutorial(true);
    }
    beginPlaying();
  };

  const dismissTutorial = () => {
    try {
      window.localStorage.setItem(TUTORIAL_SEEN_KEY, "1");
    } catch {
      // Ignore storage errors
    }
    setShowTutorial(false);
  };

  const replayToday = () => {
    saveSameDayProgress(null);
    setRoundIdx(0);
    setResults([]);
    setLastOutcome(null);
    setBurstEffect("none");
    setDropProgress(0);
    setDragOffset({ x: 0, y: 0 });
    setPhase("playing");
  };

  const handleStagePointerDown = (e: React.PointerEvent<HTMLDivElement>) => {
    if (phase !== "playing" || showTutorial) return;
    e.currentTarget.setPointerCapture(e.pointerId);
    pointerStartRef.current = { x: e.clientX, y: e.clientY };
    setDragOffset({ x: 0, y: 0 });
  };

  const handleStagePointerMove = (e: React.PointerEvent<HTMLDivElement>) => {
    if (!pointerStartRef.current || phase !== "playing" || showTutorial) return;
    const dx = e.clientX - pointerStartRef.current.x;
    const dy = e.clientY - pointerStartRef.current.y;
    setDragOffset({
      x: Math.max(-130, Math.min(130, dx)),
      y: Math.max(-24, Math.min(130, dy)),
    });
  };

  const handleStagePointerEnd = () => {
    if (!pointerStartRef.current || phase !== "playing" || showTutorial) {
      pointerStartRef.current = null;
      setDragOffset({ x: 0, y: 0 });
      return;
    }
    const { x: dx, y: dy } = dragOffset;
    pointerStartRef.current = null;

    if (Math.abs(dx) >= SWIPE_BURST_THRESHOLD_PX && Math.abs(dx) > dy * 0.85) {
      handleAnswer("pop");
      return;
    }
    if (dy >= PULL_CATCH_THRESHOLD_PX && dy >= Math.abs(dx)) {
      handleAnswer("catch");
      return;
    }
    setDragOffset({ x: 0, y: 0 });
  };

  const rankInfo = getPlayerRank(stats.totalXp);
  const currentRound = rounds[roundIdx] ?? null;
  const correctSoFar = results.filter(Boolean).length;
  const fillRatio =
    rounds.length > 0 ? 0.22 + (correctSoFar / rounds.length) * 0.68 : 0.28;
  const canResumeToday =
    phase === "intro" && results.length > 0 && roundIdx < rounds.length;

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
      className="fixed inset-0 z-50 flex items-center justify-center bg-slate-950/85 p-2 backdrop-blur-md"
      onClick={onClose}
      role="dialog"
      aria-modal="true"
      aria-label="Catch the Drop Daily Game"
    >
      <div
        onClick={(e) => e.stopPropagation()}
        className="relative flex h-[min(92dvh,740px)] w-full max-w-[420px] flex-col overflow-hidden rounded-[32px] border border-white/15 bg-gradient-to-b from-[#061021] via-[#0A172E] to-[#050C1B] text-white shadow-[0_24px_80px_rgba(0,0,0,0.75)]"
      >
        {/* Ambient Rising Bokeh Micro-Bubbles */}
        <div
          aria-hidden
          className="pointer-events-none absolute inset-0 overflow-hidden"
        >
          {AMBIENT_BUBBLES.map((b, idx) => (
            <span
              key={idx}
              className="animate-dd-game-bubble absolute bottom-6 rounded-full border border-sky-300/35 bg-sky-300/10"
              style={
                {
                  left: b.left,
                  width: `${b.size}px`,
                  height: `${b.size}px`,
                  animationDelay: b.delay,
                  "--bubble-dur": b.dur,
                } as CSSProperties
              }
            />
          ))}
        </div>

        {/* Video-Matched Frosted Glass Top HUD Bar */}
        <div className="relative z-30 flex items-center justify-between gap-2 px-3.5 pt-3.5">
          <div className="flex flex-1 items-center justify-between gap-2 rounded-2xl border border-white/15 bg-white/[0.08] px-3 py-2 backdrop-blur-xl">
            {/* Streak pill */}
            <div className="flex items-center gap-1 rounded-full bg-white/10 px-2 py-0.5">
              <Flame className="h-3.5 w-3.5 fill-amber-400 text-amber-400 drop-shadow-[0_0_6px_rgba(251,191,36,0.7)]" />
              <span className="font-mono text-xs font-extrabold text-white">
                {stats.streak}
              </span>
            </div>

            {/* 6 Glossy Droplet Progress Pips */}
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

            {/* Current Rank Name */}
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

        {/* Main Game Stage */}
        <div className="relative z-20 flex flex-1 flex-col overflow-y-auto px-4 pb-5 pt-3 no-scrollbar">
          {loading ? (
            <div className="flex flex-1 flex-col items-center justify-center text-center">
              <Loader2 className="h-7 w-7 animate-spin text-sky-400" />
              <p className="mt-3 text-xs font-semibold text-slate-300">
                Distilling today&apos;s droplets...
              </p>
            </div>
          ) : rounds.length === 0 ? (
            <div className="flex flex-1 flex-col items-center justify-center text-center">
              <p className="text-sm font-bold">
                Today&apos;s drops aren&apos;t ready yet.
              </p>
              <p className="mt-1 text-xs text-slate-400">
                Check back right after today&apos;s stories publish!
              </p>
            </div>
          ) : phase === "intro" ? (
            <div className="flex flex-1 flex-col justify-between gap-4">
              <div className="mt-1 flex items-center justify-center gap-1.5">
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
              </div>

              {summaryTab === "leaderboard" ? (
                <div className="flex-1 overflow-y-auto pr-0.5">
                  {renderLeaderboard()}
                </div>
              ) : (
                <>
                  <div className="rounded-[26px] border border-white/15 bg-white/[0.06] p-5 text-center backdrop-blur-xl">
                    <h2 className="text-xl font-extrabold tracking-tight">
                      Catch the Drop
                    </h2>
                    <p className="mt-1.5 text-xs leading-relaxed text-slate-300">
                      <strong>Pull Down ↓</strong> to catch{" "}
                      <span className="text-emerald-300">Real News</span> ·{" "}
                      <strong>Swipe ↔</strong> to burst{" "}
                      <span className="text-rose-300">Fake Myths</span>
                    </p>
                    <div className="mt-2.5 flex justify-center">
                      <button
                        type="button"
                        onClick={() => setShowTutorial(true)}
                        className="inline-flex items-center gap-1 rounded-full border border-white/15 bg-white/[0.06] px-3 py-1 text-[10.5px] font-semibold text-sky-200 transition hover:bg-white/15"
                      >
                        <HelpCircle className="h-3 w-3" />
                        How to Play
                      </button>
                    </div>
                    <div className="mt-3 flex flex-wrap items-center justify-center gap-1.5 text-[10.5px] font-semibold">
                      <span className="rounded-full border border-emerald-400/30 bg-emerald-500/15 px-2.5 py-0.5 text-emerald-200">
                        +5 XP Daily Complete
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

                  <CrystalGlass fillRatio={fillRatio} splashing={false} />

                  <button
                    type="button"
                    onClick={startOrResumeRun}
                    className="w-full rounded-full bg-gradient-to-r from-emerald-400 via-teal-400 to-cyan-400 py-3.5 text-sm font-extrabold text-slate-950 shadow-[0_8px_28px_rgba(52,211,153,0.4)] transition hover:brightness-110 active:scale-[0.98]"
                  >
                    {canResumeToday
                      ? `Resume Drop ${roundIdx + 1} / ${rounds.length}`
                      : `Play Today's ${rounds.length} Drops`}
                  </button>
                </>
              )}
            </div>
          ) : phase === "playing" && currentRound ? (
            <div className="flex flex-1 flex-col justify-between">
              {/* Gesture-First Open Playfield Arena */}
              <div
                onPointerDown={handleStagePointerDown}
                onPointerMove={handleStagePointerMove}
                onPointerUp={handleStagePointerEnd}
                onPointerCancel={handleStagePointerEnd}
                className="relative flex-1 cursor-grab touch-none select-none overflow-hidden active:cursor-grabbing"
              >
                {/* Live directional intent aura */}
                {Math.abs(dragOffset.x) > 18 &&
                  Math.abs(dragOffset.x) > dragOffset.y * 0.85 && (
                    <div className="pointer-events-none absolute inset-x-0 top-3 z-30 flex justify-center">
                      <span className="rounded-full border border-rose-400/50 bg-rose-500/25 px-3 py-1 text-[11px] font-extrabold tracking-wide text-rose-200 backdrop-blur-md">
                        ← RELEASE TO BURST →
                      </span>
                    </div>
                  )}
                {dragOffset.y > 18 && dragOffset.y >= Math.abs(dragOffset.x) && (
                  <div className="pointer-events-none absolute inset-x-0 top-3 z-30 flex justify-center">
                    <span className="rounded-full border border-emerald-400/50 bg-emerald-500/25 px-3 py-1 text-[11px] font-extrabold tracking-wide text-emerald-200 backdrop-blur-md">
                      ↓ RELEASE TO CATCH
                    </span>
                  </div>
                )}

                {/* Falling Headline Pill + Glossy Water Droplet following finger/pointer */}
                <div
                  className="absolute inset-x-2 z-20 flex flex-col items-center transition-transform duration-75"
                  style={{
                    top: `${4 + dropProgress * 0.44}%`,
                    transform: `translate3d(${dragOffset.x}px, ${dragOffset.y}px, 0) rotate(${dragOffset.x * 0.1}deg)`,
                  }}
                >
                  <div
                    className={`max-w-[330px] rounded-2xl border px-4 py-2.5 text-center shadow-[0_8px_28px_rgba(0,0,0,0.45)] backdrop-blur-xl transition-colors ${
                      Math.abs(dragOffset.x) >= SWIPE_BURST_THRESHOLD_PX
                        ? "border-rose-400/70 bg-rose-500/20"
                        : dragOffset.y >= PULL_CATCH_THRESHOLD_PX
                        ? "border-emerald-400/70 bg-emerald-500/20"
                        : "border-white/20 bg-white/[0.1]"
                    }`}
                  >
                    <p className="text-[13.5px] font-bold leading-snug text-white">
                      {currentRound.claim}
                    </p>
                  </div>

                  {/* Glossy 3D Translucent Teardrop */}
                  <div className="mt-2.5">
                    <svg
                      width="48"
                      height="62"
                      viewBox="0 0 46 60"
                      aria-hidden
                      className="drop-shadow-[0_10px_22px_rgba(56,189,248,0.55)]"
                    >
                      <defs>
                        <radialGradient
                          id="ddHeroDroplet"
                          cx="36%"
                          cy="35%"
                          r="68%"
                        >
                          <stop offset="0%" stopColor="rgba(224,242,254,0.88)" />
                          <stop offset="45%" stopColor="rgba(56,189,248,0.48)" />
                          <stop offset="85%" stopColor="rgba(14,165,233,0.62)" />
                          <stop offset="100%" stopColor="rgba(186,230,253,0.9)" />
                        </radialGradient>
                      </defs>
                      <path
                        d="M23 3 C23 3 5 26 5 39 C5 49 13 57 23 57 C33 57 41 49 41 39 C41 26 23 3 23 3 Z"
                        fill="url(#ddHeroDroplet)"
                        stroke="rgba(224,242,254,0.65)"
                        strokeWidth="1.4"
                      />
                      <ellipse
                        cx="16"
                        cy="36"
                        rx="3.4"
                        ry="7.5"
                        transform="rotate(-18 16 36)"
                        fill="rgba(255,255,255,0.62)"
                      />
                    </svg>
                  </div>
                </div>

                {/* Crystal Glass anchored at bottom of playfield */}
                <div className="pointer-events-none absolute inset-x-0 bottom-2 z-10">
                  <CrystalGlass fillRatio={fillRatio} splashing={false} />
                </div>
              </div>

              {/* Subtle Gesture Hints (also tappable for desktop/accessibility) */}
              <div className="mt-2 grid grid-cols-2 gap-2.5 pt-1">
                <button
                  type="button"
                  onClick={() => handleAnswer("catch")}
                  className="inline-flex items-center justify-center gap-1.5 rounded-full border border-emerald-400/35 bg-emerald-500/15 py-2.5 text-xs font-bold text-emerald-200 backdrop-blur-md transition hover:bg-emerald-500/25 active:scale-95"
                >
                  <ArrowDown className="h-3.5 w-3.5 stroke-[2.6]" />
                  <span>Pull Down · Catch</span>
                </button>
                <button
                  type="button"
                  onClick={() => handleAnswer("pop")}
                  className="inline-flex items-center justify-center gap-1.5 rounded-full border border-rose-400/35 bg-rose-500/15 py-2.5 text-xs font-bold text-rose-200 backdrop-blur-md transition hover:bg-rose-500/25 active:scale-95"
                >
                  <ArrowLeftRight className="h-3.5 w-3.5 stroke-[2.5]" />
                  <span>Swipe · Burst</span>
                </button>
              </div>
            </div>
          ) : phase === "feedback" && lastOutcome ? (
            /* Minimal punchy flash feedback — NO explanation text, auto-advances in 900ms */
            <div className="flex flex-1 flex-col items-center justify-between py-6">
              <div className="flex flex-1 flex-col items-center justify-center">
                {burstEffect === "pop" ? (
                  <div
                    key={`pop-${splashKey}`}
                    aria-hidden
                    className="pointer-events-none relative flex h-44 w-44 items-center justify-center"
                  >
                    {STARBURST_RAYS.map((ray, i) => (
                      <span
                        key={i}
                        className="animate-dd-game-starburst absolute left-1/2 top-1/2 h-7 w-1 rounded-full"
                        style={
                          {
                            backgroundColor: ray.color,
                            animationDelay: ray.delay,
                            "--ray-deg": ray.deg,
                          } as CSSProperties
                        }
                      />
                    ))}
                    <p className="animate-dd-game-flash text-3xl font-black tracking-wide text-white drop-shadow-[0_0_20px_rgba(244,114,182,0.95)]">
                      BUSTED!
                    </p>
                  </div>
                ) : (
                  <p
                    key={`banner-${splashKey}`}
                    className={`animate-dd-game-flash text-center text-3xl font-black tracking-tight ${
                      lastOutcome.correct
                        ? "text-cyan-300 drop-shadow-[0_0_20px_rgba(56,189,248,0.9)]"
                        : "text-rose-300 drop-shadow-[0_0_16px_rgba(251,113,133,0.75)]"
                    }`}
                  >
                    {lastOutcome.correct
                      ? "CAUGHT!"
                      : lastOutcome.round.is_real
                      ? "THAT WAS REAL"
                      : "THAT WAS A MYTH"}
                  </p>
                )}
              </div>

              <CrystalGlass
                key={`glass-${splashKey}`}
                fillRatio={fillRatio}
                splashing={burstEffect === "catch"}
              />
            </div>
          ) : (
            /* Video-Matched Frame 00:09 Victory Screen + Top 10 Leaderboard + Stories */
            <div className="flex flex-1 flex-col justify-between gap-3">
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
                <>
                  {/* Frosted Glass Victory Card matching Frame 00:09 */}
                  <div className="rounded-[26px] border border-white/20 bg-white/[0.08] p-5 text-center shadow-[0_12px_40px_rgba(0,0,0,0.4)] backdrop-blur-2xl">
                    <div className="flex items-center justify-center gap-2">
                      {results.map((ok, i) => (
                        <TeardropGlyph
                          key={i}
                          state={ok ? "filled" : "missed"}
                          size={22}
                        />
                      ))}
                    </div>

                    <p className="mt-2.5 text-2xl font-black tracking-tight text-white">
                      {correctSoFar}/{rounds.length || results.length}
                    </p>
                    <p className="mt-1 text-xs font-semibold text-cyan-200">
                      +{earnedXp} XP earned{" "}
                      {earnedXp > 5 ? "(+5 daily · +1 perfect bonus)" : "(+5 daily)"}
                    </p>

                    {/* Glowing Single-Track Rank Progress Bar */}
                    <div className="mt-4">
                      <div className="relative h-2 w-full rounded-full bg-white/15">
                        <div
                          className="relative h-full rounded-full bg-gradient-to-r from-sky-400 via-cyan-300 to-white shadow-[0_0_12px_rgba(56,189,248,0.85)] transition-all duration-700"
                          style={{ width: `${rankInfo.overallProgressPct}%` }}
                        >
                          <span className="absolute -right-1.5 top-1/2 h-3.5 w-3.5 -translate-y-1/2 rounded-full bg-white shadow-[0_0_10px_#fff]" />
                        </div>
                      </div>
                      <div className="mt-2.5 flex items-center justify-between text-[9.5px] font-semibold text-slate-400">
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
                        onClick={replayToday}
                        className="rounded-full border border-white/15 bg-white/[0.05] px-4 py-2.5 text-xs font-semibold text-slate-300 transition hover:bg-white/10"
                      >
                        Replay
                      </button>
                    </div>

                    {rounds.some((r) => r.is_real) && (
                      <button
                        type="button"
                        onClick={() => setSummaryTab("stories")}
                        className="mt-3 inline-flex w-full items-center justify-center gap-1.5 rounded-2xl border border-sky-400/35 bg-sky-500/15 px-4 py-2.5 text-xs font-bold text-sky-200 transition hover:bg-sky-500/25"
                      >
                        <BookOpen className="h-3.5 w-3.5" />
                        <span>Read Today&apos;s Real Stories</span>
                        <ArrowRight className="h-3.5 w-3.5" />
                      </button>
                    )}
                  </div>

                  {/* Radiant Turquoise Filled Crystal Glass below Victory Card */}
                  <CrystalGlass
                    fillRatio={Math.max(0.45, fillRatio)}
                    splashing={false}
                    radiant
                  />
                </>
              ) : summaryTab === "leaderboard" ? (
                <div className="flex-1 overflow-y-auto pr-0.5">
                  {renderLeaderboard()}
                </div>
              ) : (
                <div className="flex-1 space-y-2.5 overflow-y-auto pr-0.5">
                  <p className="px-1 text-xs font-bold text-sky-200">
                    📰 Today&apos;s Real Stories — Tap to Read Full Brief
                  </p>
                  {rounds
                    .filter((r) => r.is_real)
                    .map((r) => (
                      <div
                        key={r.id}
                        className="flex items-center justify-between gap-3 rounded-2xl border border-sky-400/20 bg-white/[0.06] p-3.5 text-left"
                      >
                        <div className="min-w-0 flex-1">
                          <span className="inline-block rounded-full bg-emerald-500/20 px-2 py-0.5 text-[9.5px] font-extrabold tracking-wide text-emerald-300">
                            REAL · {r.source_tag}
                          </span>
                          <p className="mt-1.5 text-xs font-bold leading-snug text-white">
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
                              className="inline-flex shrink-0 items-center gap-1 rounded-full bg-gradient-to-r from-sky-400 to-cyan-400 px-3 py-1.5 text-[11px] font-extrabold text-slate-950 transition hover:brightness-110"
                            >
                              <span>Read</span>
                              <ArrowRight className="h-3 w-3" />
                            </button>
                          ) : (
                            <Link
                              href={`/drop/${r.drop_id}`}
                              onClick={onClose}
                              className="inline-flex shrink-0 items-center gap-1 rounded-full bg-gradient-to-r from-sky-400 to-cyan-400 px-3 py-1.5 text-[11px] font-extrabold text-slate-950 transition hover:brightness-110"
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
          )}
        </div>

        {/* Interactive First-Time Gesture Tutorial Overlay */}
        {showTutorial && (
          <div className="absolute inset-0 z-40 flex flex-col justify-between bg-[#050C1B]/95 p-5 backdrop-blur-xl">
            <div className="flex items-center justify-between">
              <span className="text-xs font-extrabold uppercase tracking-wider text-sky-300">
                How to Play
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

            <div className="space-y-3.5">
              <h3 className="text-center text-xl font-black text-white">
                Catch Real News. Burst Myths.
              </h3>

              <div className="rounded-2xl border border-emerald-400/35 bg-emerald-500/10 p-4">
                <div className="flex items-center gap-3">
                  <span className="flex h-11 w-11 shrink-0 items-center justify-center rounded-2xl bg-emerald-400/20 text-emerald-300">
                    <ArrowDown className="h-6 w-6 stroke-[2.6]" />
                  </span>
                  <div>
                    <p className="text-sm font-extrabold text-emerald-200">
                      Pull Down ↓ to Catch
                    </p>
                    <p className="mt-0.5 text-xs leading-relaxed text-slate-300">
                      Think the falling headline is <strong>Real News</strong>?
                      Pull the drop down into the crystal glass!
                    </p>
                  </div>
                </div>
              </div>

              <div className="rounded-2xl border border-rose-400/35 bg-rose-500/10 p-4">
                <div className="flex items-center gap-3">
                  <span className="flex h-11 w-11 shrink-0 items-center justify-center rounded-2xl bg-rose-400/20 text-rose-300">
                    <ArrowLeftRight className="h-6 w-6 stroke-[2.5]" />
                  </span>
                  <div>
                    <p className="text-sm font-extrabold text-rose-200">
                      Swipe Left or Right ↔ to Burst
                    </p>
                    <p className="mt-0.5 text-xs leading-relaxed text-slate-300">
                      Spotted a <strong>Fake Myth</strong>? Swipe the drop
                      sideways to burst it before it lands!
                    </p>
                  </div>
                </div>
              </div>

              <p className="text-center text-[11px] leading-relaxed text-slate-400">
                Earn <strong>+5 XP</strong> daily (+1 XP bonus for all correct,
                -2 XP if you miss a day). Read all real stories after the game!
              </p>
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
