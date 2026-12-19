"use client";

import { useCallback, useEffect, useMemo, useRef, useState } from "react";
import {
  ArrowDown,
  Check,
  Flame,
  HelpCircle,
  Loader2,
  Share2,
  Sparkles,
  Timer,
  TrendingDown,
  TrendingUp,
  Trophy,
  Volume2,
  VolumeX,
  Waves,
  X,
} from "lucide-react";

import { DailyQuestsCard } from "@/components/pwa/daily-quests-card";
import {
  getStormIdentitySentence,
  StormAvatar,
  StormAvatarPreviewModal,
  StormEvolutionOverlay,
} from "@/components/pwa/storm-avatar";
import { StoryWheel, type StoryWheelItem } from "@/components/pwa/story-wheel";
import { usePreferences } from "@/components/settings/preferences-provider";
import {
  useClaimGameQuestMutation,
  useDailyGameQuery,
  useSubmitGameScoreMutation,
} from "@/hooks/use-daily-queries";
import { CatchTheDropAudioEngine } from "@/lib/game/catch-the-drop-audio";
import {
  CatchTheDropCanvasEngine,
  type DropActionOutcome,
} from "@/lib/game/catch-the-drop-engine";
import { CatchTheDropHaptics } from "@/lib/game/catch-the-drop-haptics";
import {
  buildShareScorecard,
  calculateBonusXpFromQuests,
  calculateNetXpAndPenalty,
  calculateRunXp,
  calculateStreak,
  DAILY_QUEST_REWARDS,
  DROP_RANK_TIERS,
  getPlayerRank,
  getTodayIstEditionDate,
  mergeStormRushQuestEntries,
  type DailyGameStats,
  type DailyQuestId,
  type DropRankTier,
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
const LOCAL_READS_KEY = "dd_quest_reads_v1";
const TUTORIAL_SEEN_KEY = "dd_game_tutorial_seen_v1";
const SOUND_MUTED_KEY = "dd_game_sound_muted_v1";
const PREV_LEADERBOARD_RANK_KEY = "dd_game_prev_rank_v1";
const FEEDBACK_AUTO_ADVANCE_MS = 900;
const STORM_RUSH_LIVES = 3;

function readTodayStoryReads(editionDate: string): string[] {
  try {
    const raw = window.localStorage.getItem(LOCAL_READS_KEY);
    if (!raw) return [];
    const parsed = JSON.parse(raw) as { editionDate?: string; ids?: string[] };
    if (parsed.editionDate !== editionDate || !Array.isArray(parsed.ids)) {
      return [];
    }
    return parsed.ids.filter((v): v is string => typeof v === "string");
  } catch {
    return [];
  }
}

function recordTodayStoryRead(editionDate: string, dropId: string): string[] {
  const prev = readTodayStoryReads(editionDate);
  const next = prev.includes(dropId) ? prev : [...prev, dropId];
  try {
    window.localStorage.setItem(
      LOCAL_READS_KEY,
      JSON.stringify({ editionDate, ids: next })
    );
  } catch {
    // Ignore storage errors
  }
  return next;
}

function readSavedLeaderboardRank(): number | null {
  try {
    const raw = window.localStorage.getItem(PREV_LEADERBOARD_RANK_KEY);
    if (!raw) return null;
    const parsed = Number.parseInt(raw, 10);
    return Number.isFinite(parsed) && parsed > 0 ? parsed : null;
  } catch {
    return null;
  }
}

function saveLeaderboardRank(rank: number): void {
  try {
    window.localStorage.setItem(PREV_LEADERBOARD_RANK_KEY, String(rank));
  } catch {
    // Ignore storage errors
  }
}

function getVisualLadderPct(xp: number): number {
  const safeXp = Math.max(0, xp);
  const tierCount = DROP_RANK_TIERS.length - 1;
  let idx = 0;
  for (let i = 0; i < DROP_RANK_TIERS.length; i += 1) {
    if (safeXp >= DROP_RANK_TIERS[i].minXp) {
      idx = i;
    }
  }
  const current = DROP_RANK_TIERS[idx];
  const next = DROP_RANK_TIERS[idx + 1] ?? null;
  if (!next) return 100;
  const span = Math.max(1, next.minXp - current.minXp);
  const fill = Math.min(1, Math.max(0, (safeXp - current.minXp) / span));
  const curved = Math.pow(fill, 0.55);
  return Math.min(100, Math.max(0, ((idx + curved) / tierCount) * 100));
}

function getGlassCompletionMessage(score: number, total: number): {
  title: string;
  body: string;
  tone: "full" | "half" | "low";
} {
  if (total > 0 && score >= total) {
    return {
      title: "Glass Full & Overflowing! ✨",
      body: "You gathered all the important headlines today — nothing slipped past you!",
      tone: "full",
    };
  }
  if (score >= Math.max(2, Math.ceil(total * 0.35))) {
    return {
      title: "Half Water, Half Air — Never Empty 🌤️",
      body: "No worries! Your glass is filled with half water and half air, not empty. See you tomorrow — stay updated and spin through the drops you missed!",
      tone: "half",
    };
  }
  return {
    title: "Every Ocean Starts With One Drop 🌊",
    body: "No worries — spin the Story Wheel below to catch up on today's real headlines. Tomorrow is your comeback!",
    tone: "low",
  };
}

function durationForRound(index: number, isRush = false): number {
  if (isRush) {
    return Math.max(3.2, Math.min(4.6, 4.6 - index * 0.14));
  }
  return Math.max(4.7, Math.min(6.0, 6.0 - index * 0.24));
}

interface LocalScoreEntry {
  editionDate: string;
  score: number;
  totalRounds: number;
  results: boolean[];
  bonusXp?: number;
  completedQuests?: string[];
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
      todayBonusXp: todayEntry?.bonusXp ?? 0,
      completedQuests: Array.isArray(todayEntry?.completedQuests)
        ? todayEntry!.completedQuests
        : [],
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
      todayBonusXp: 0,
      completedQuests: [],
    };
  }
}

function saveLocalScore(entry: LocalScoreEntry): DailyGameStats {
  try {
    const raw = window.localStorage.getItem(LOCAL_HISTORY_KEY);
    const prev: LocalScoreEntry[] = raw ? JSON.parse(raw) : [];
    const existingToday = Array.isArray(prev)
      ? prev.find((item) => item.editionDate === entry.editionDate)
      : undefined;
    const filtered = Array.isArray(prev)
      ? prev.filter((item) => item.editionDate !== entry.editionDate)
      : [];
    const mergedEntry: LocalScoreEntry = {
      ...entry,
      bonusXp: entry.bonusXp ?? existingToday?.bonusXp ?? 0,
      completedQuests:
        entry.completedQuests ?? existingToday?.completedQuests ?? [],
    };
    const next = [mergedEntry, ...filtered].slice(0, 180);
    window.localStorage.setItem(LOCAL_HISTORY_KEY, JSON.stringify(next));
  } catch {
    // Ignore storage errors
  }
  return readLocalStats(entry.editionDate);
}

function saveLocalQuestClaim(
  editionDate: string,
  questId: DailyQuestId,
  rushScore?: number
): { stats: DailyGameStats; newlyAwarded: number } {
  let newlyAwarded = 0;
  try {
    const raw = window.localStorage.getItem(LOCAL_HISTORY_KEY);
    const prev: LocalScoreEntry[] = raw ? JSON.parse(raw) : [];
    const list = Array.isArray(prev) ? prev : [];
    const existing = list.find((item) => item.editionDate === editionDate);
    const prevQuests = Array.isArray(existing?.completedQuests)
      ? existing!.completedQuests
      : [];

    let nextQuests: string[];
    if (questId === "storm_rush") {
      const merged = mergeStormRushQuestEntries(prevQuests, rushScore ?? 10);
      nextQuests = merged.nextQuests;
      newlyAwarded = merged.deltaAwarded;
    } else {
      const alreadyDone = prevQuests.includes(questId);
      nextQuests = alreadyDone ? prevQuests : [...prevQuests, questId];
      newlyAwarded = alreadyDone ? 0 : DAILY_QUEST_REWARDS[questId];
    }
    const nextBonus = calculateBonusXpFromQuests(nextQuests);

    const updatedEntry: LocalScoreEntry = existing
      ? {
          ...existing,
          bonusXp: nextBonus,
          completedQuests: nextQuests,
        }
      : {
          editionDate,
          score: 0,
          totalRounds: 6,
          results: [],
          bonusXp: nextBonus,
          completedQuests: nextQuests,
        };
    const filtered = list.filter((item) => item.editionDate !== editionDate);
    window.localStorage.setItem(
      LOCAL_HISTORY_KEY,
      JSON.stringify([updatedEntry, ...filtered].slice(0, 180))
    );
  } catch {
    // Ignore storage errors
  }
  return { stats: readLocalStats(editionDate), newlyAwarded };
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
  const { preferences } = usePreferences();
  const isLight = preferences.theme === "light";
  const isAmoled = preferences.theme === "amoled";

  const { data: gameData, isPending: gamePending } = useDailyGameQuery(open);
  const { mutateAsync: submitGameScore } = useSubmitGameScoreMutation();
  const { mutateAsync: claimGameQuest } = useClaimGameQuestMutation();

  const [editionDate, setEditionDate] = useState(getTodayIstEditionDate());
  const [rounds, setRounds] = useState<GameRound[]>([]);
  const [rushRounds, setRushRounds] = useState<GameRound[]>([]);
  const [gameMode, setGameMode] = useState<"daily" | "rush">("daily");
  const [rushLives, setRushLives] = useState(STORM_RUSH_LIVES);
  const [rushResults, setRushResults] = useState<boolean[]>([]);
  const [rushBanner, setRushBanner] = useState<{
    won: boolean;
    survived: number;
    total: number;
    bonusXp: number;
  } | null>(null);
  const [readsToday, setReadsToday] = useState(0);
  const [stats, setStats] = useState<DailyGameStats>({
    streak: 0,
    totalXp: 0,
    missedDaysPenalty: 0,
    gamesPlayed: 0,
    playedToday: false,
    todayScore: null,
    todayResults: [],
    todayBonusXp: 0,
    completedQuests: [],
  });
  const [leaderboard, setLeaderboard] = useState<LeaderboardEntry[]>([]);

  const [phase, setPhase] = useState<"intro" | "playing" | "feedback" | "summary">("intro");
  const [summaryTab, setSummaryTab] = useState<"victory" | "leaderboard">("victory");
  const [roundIdx, setRoundIdx] = useState(0);
  const [results, setResults] = useState<boolean[]>([]);
  const [feedbackBanner, setFeedbackBanner] = useState<{
    label: string;
    tone: "catch" | "burst" | "wrong";
  } | null>(null);
  const [earnedXp, setEarnedXp] = useState(0);
  const [displayedXp, setDisplayedXp] = useState(0);
  const [xpRollTarget, setXpRollTarget] = useState<{
    from: number;
    to: number;
    playSound: boolean;
  } | null>(null);
  const [xpAnimating, setXpAnimating] = useState(false);
  const [previewRank, setPreviewRank] = useState<DropRankTier | null>(null);
  const [evolutionBanner, setEvolutionBanner] = useState<{
    from: DropRankTier;
    to: DropRankTier;
    newXp: number;
  } | null>(null);
  const [leaderboardDelta, setLeaderboardDelta] = useState<{
    delta: number;
    isNew: boolean;
  } | null>(null);
  const [copiedShare, setCopiedShare] = useState(false);
  const [showTutorial, setShowTutorial] = useState(false);
  const [soundMuted, setSoundMuted] = useState<boolean>(() => {
    if (typeof window === "undefined") return false;
    try {
      return window.localStorage.getItem(SOUND_MUTED_KEY) === "1";
    } catch {
      return false;
    }
  });

  const canvasRef = useRef<HTMLCanvasElement | null>(null);
  const engineRef = useRef<CatchTheDropCanvasEngine | null>(null);
  const audioRef = useRef<CatchTheDropAudioEngine | null>(null);
  const pillRef = useRef<HTMLDivElement | null>(null);
  const initializedOpenRef = useRef<boolean>(false);
  const autoAdvanceTimerRef = useRef<number | null>(null);

  const toggleSound = () => {
    setSoundMuted((prev) => {
      const next = !prev;
      try {
        window.localStorage.setItem(SOUND_MUTED_KEY, next ? "1" : "0");
      } catch {
        // Ignore storage errors
      }
      audioRef.current?.setMuted(next);
      return next;
    });
  };

  // Latest state refs for 60fps Canvas callback without tearing down the engine
  const stateRef = useRef({
    editionDate,
    rounds,
    rushRounds,
    gameMode,
    rushLives,
    rushResults,
    roundIdx,
    results,
    phase,
    totalXp: stats.totalXp,
  });
  stateRef.current = {
    editionDate,
    rounds,
    rushRounds,
    gameMode,
    rushLives,
    rushResults,
    roundIdx,
    results,
    phase,
    totalXp: stats.totalXp,
  };

  // Step-by-step RPG XP bar growth animation with ascending chime sound on every +1 XP
  useEffect(() => {
    if (!xpRollTarget) {
      setDisplayedXp(stats.totalXp);
      setXpAnimating(false);
      return;
    }
    const { from, to, playSound } = xpRollTarget;
    if (to <= from) {
      setDisplayedXp(to);
      setXpAnimating(false);
      return;
    }

    const totalGain = to - from;
    const stepSize = totalGain > 18 ? Math.ceil(totalGain / 14) : 1;
    const totalSteps = Math.max(1, Math.ceil(totalGain / stepSize));
    const stepMs = Math.max(95, Math.min(165, Math.round(920 / totalSteps)));

    setDisplayedXp(from);
    setXpAnimating(true);

    let step = 0;
    let intervalId: number | null = null;
    const startDelay = window.setTimeout(() => {
      intervalId = window.setInterval(() => {
        step += 1;
        const nextVal = Math.min(to, from + step * stepSize);
        setDisplayedXp(nextVal);
        if (playSound) {
          audioRef.current?.playXpTick(step - 1, totalSteps);
          CatchTheDropHaptics.wheelTick();
        }
        if (nextVal >= to) {
          if (intervalId !== null) window.clearInterval(intervalId);
          setXpAnimating(false);
          if (playSound) {
            window.setTimeout(() => {
              audioRef.current?.playXpComplete();
            }, 90);
          }
        }
      }, stepMs);
    }, 360);

    return () => {
      window.clearTimeout(startDelay);
      if (intervalId !== null) window.clearInterval(intervalId);
    };
  }, [xpRollTarget, stats.totalXp]);

  const computeLeaderboardMovement = useCallback((entries: LeaderboardEntry[]) => {
    const myIdx = entries.findIndex((e) => e.is_me);
    if (myIdx < 0) {
      setLeaderboardDelta(null);
      return;
    }
    const currentRank = myIdx + 1;
    const prevRank = readSavedLeaderboardRank();
    saveLeaderboardRank(currentRank);
    if (prevRank === null) {
      setLeaderboardDelta({ delta: 0, isNew: true });
      return;
    }
    const delta = prevRank - currentRank;
    setLeaderboardDelta({ delta, isNew: false });
    if (delta > 0) {
      CatchTheDropHaptics.rankClimb();
    }
  }, []);

  const loading = gamePending && rounds.length === 0;

  const claimQuestBonus = useCallback(
    async (questId: DailyQuestId, rushScore?: number): Promise<number> => {
      const currentDate = stateRef.current.editionDate;
      const preXp = stateRef.current.totalXp;
      const preRank = getPlayerRank(preXp).current;

      const localClaim = saveLocalQuestClaim(currentDate, questId, rushScore);
      setStats((prev) => ({
        ...prev,
        totalXp: Math.max(prev.totalXp, localClaim.stats.totalXp),
        todayBonusXp: Math.max(
          prev.todayBonusXp ?? 0,
          localClaim.stats.todayBonusXp ?? 0
        ),
        completedQuests:
          localClaim.stats.completedQuests ?? prev.completedQuests ?? [],
      }));

      let finalXp = Math.max(preXp, localClaim.stats.totalXp);
      let awarded = localClaim.newlyAwarded;

      try {
        const res = await claimGameQuest({
          editionDate: currentDate,
          questId,
          rushScore,
        });
        if (res.saved && res.stats) {
          setStats(res.stats);
          finalXp = res.stats.totalXp;
        }
        if (typeof res.bonusAwarded === "number") {
          awarded = res.bonusAwarded;
        }
        if (Array.isArray(res.leaderboard)) {
          setLeaderboard(res.leaderboard);
          computeLeaderboardMovement(res.leaderboard);
        }
      } catch {
        // Local quest claim already reflected
      }

      if (finalXp > preXp) {
        setXpRollTarget({ from: preXp, to: finalXp, playSound: true });
        const postRank = getPlayerRank(finalXp).current;
        if (postRank.minXp > preRank.minXp) {
          setEvolutionBanner({
            from: preRank,
            to: postRank,
            newXp: finalXp,
          });
          audioRef.current?.playEvolution();
          CatchTheDropHaptics.evolve();
        }
      }
      return awarded;
    },
    [claimGameQuest, computeLeaderboardMovement]
  );

  const finishStormRush = useCallback(
    async (finalRushResults: boolean[], won: boolean) => {
      const total = stateRef.current.rushRounds.length || finalRushResults.length || 10;
      const correctCount = finalRushResults.filter(Boolean).length;
      setGameMode("daily");
      setSummaryTab("victory");
      setPhase("summary");
      audioRef.current?.stopMusic();
      const gotXp = correctCount > 0;
      if (won || gotXp) {
        audioRef.current?.playVictory(correctCount >= total);
        CatchTheDropHaptics.victory(correctCount >= total);
        engineRef.current?.setIdleMode(
          Math.max(0.35, 0.25 + (correctCount / Math.max(1, total)) * 0.71)
        );
        engineRef.current?.setFullGlassOverflow(correctCount >= total);
        const awarded = await claimQuestBonus("storm_rush", correctCount);
        setRushBanner({
          won: correctCount >= total || won,
          survived: correctCount,
          total,
          bonusXp: awarded,
        });
      } else {
        audioRef.current?.playMiss();
        CatchTheDropHaptics.miss();
        engineRef.current?.setIdleMode(0.35);
        engineRef.current?.setFullGlassOverflow(false);
        setRushBanner({ won: false, survived: 0, total, bonusXp: 0 });
      }
    },
    [claimQuestBonus]
  );

  const finishGame = useCallback(
    async (finalResults: boolean[]) => {
      const currentRounds = stateRef.current.rounds;
      const currentDate = stateRef.current.editionDate;
      const preRunXp = stateRef.current.totalXp;
      const preRank = getPlayerRank(preRunXp).current;
      const score = finalResults.filter(Boolean).length;
      const totalRounds = currentRounds.length || finalResults.length || 6;
      const isFullGlass = totalRounds > 0 && score >= totalRounds;
      const xp = calculateRunXp(score, totalRounds);
      saveSameDayProgress(null);
      setEarnedXp(xp);
      setSummaryTab("victory");
      setPhase("summary");
      audioRef.current?.stopMusic();
      audioRef.current?.playVictory(isFullGlass);
      CatchTheDropHaptics.victory(isFullGlass);
      engineRef.current?.setIdleMode(
        isFullGlass ? 0.96 : Math.max(0.32, 0.24 + (score / totalRounds) * 0.64)
      );
      engineRef.current?.setFullGlassOverflow(isFullGlass);

      const localUpdated = saveLocalScore({
        editionDate: currentDate,
        score,
        totalRounds,
        results: finalResults,
      });
      setStats(localUpdated);

      let finalTotalXp = localUpdated.totalXp;

      try {
        const saved = await submitGameScore({
          editionDate: currentDate,
          score,
          totalRounds,
          results: finalResults,
        });
        if (saved.saved && saved.stats) {
          setStats(saved.stats);
          finalTotalXp = saved.stats.totalXp;
        }
        if (Array.isArray(saved.leaderboard)) {
          setLeaderboard(saved.leaderboard);
          computeLeaderboardMovement(saved.leaderboard);
        }
      } catch {
        // Local stats already updated
      }

      const rollFrom =
        finalTotalXp > preRunXp
          ? preRunXp
          : Math.max(0, finalTotalXp - xp);
      setXpRollTarget({ from: rollFrom, to: finalTotalXp, playSound: true });
      const postRank = getPlayerRank(finalTotalXp).current;
      if (postRank.minXp > preRank.minXp) {
        setEvolutionBanner({
          from: preRank,
          to: postRank,
          newXp: finalTotalXp,
        });
        audioRef.current?.playEvolution();
        CatchTheDropHaptics.evolve();
      }
    },
    [submitGameScore, computeLeaderboardMovement]
  );

  const handleEngineOutcome = useCallback(
    (outcome: DropActionOutcome) => {
      const snap = stateRef.current;
      if (snap.phase !== "playing") return;
      const isRush = snap.gameMode === "rush";
      const activeList = isRush ? snap.rushRounds : snap.rounds;
      const round = activeList[snap.roundIdx];
      if (!round) return;

      const correct =
        outcome === "caught"
          ? round.is_real
          : outcome === "burst"
          ? !round.is_real
          : false;

      if (outcome === "caught") {
        audioRef.current?.playCatch(correct);
        CatchTheDropHaptics.catchDrop(correct);
      } else if (outcome === "burst") {
        audioRef.current?.playBurst(correct);
        CatchTheDropHaptics.burstDrop(correct);
      } else {
        audioRef.current?.playMiss();
        CatchTheDropHaptics.miss();
      }

      const prevList = isRush ? snap.rushResults : snap.results;
      const updatedResults = [...prevList, correct];
      const total = activeList.length || (isRush ? 10 : 6);
      const correctCount = updatedResults.filter(Boolean).length;
      const nextLives = isRush
        ? Math.max(0, snap.rushLives - (correct ? 0 : 1))
        : snap.rushLives;

      engineRef.current?.setFillRatio(0.2 + (correctCount / total) * 0.72);

      if (!isRush && snap.roundIdx + 1 < total) {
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

      if (isRush) {
        setRushResults(updatedResults);
        setRushLives(nextLives);
      } else {
        setResults(updatedResults);
      }
      setFeedbackBanner({ label, tone });
      setPhase("feedback");

      if (autoAdvanceTimerRef.current !== null) {
        window.clearTimeout(autoAdvanceTimerRef.current);
      }
      const nextIdx = snap.roundIdx + 1;
      autoAdvanceTimerRef.current = window.setTimeout(() => {
        autoAdvanceTimerRef.current = null;
        if (isRush) {
          if (nextLives <= 0) {
            void finishStormRush(updatedResults, false);
          } else if (nextIdx >= activeList.length) {
            void finishStormRush(updatedResults, true);
          } else {
            setRoundIdx(nextIdx);
            setFeedbackBanner(null);
            setPhase("playing");
            engineRef.current?.setPaused(false);
            engineRef.current?.spawnDrop(durationForRound(nextIdx, true));
            audioRef.current?.playSpawn();
          }
        } else if (nextIdx >= activeList.length) {
          void finishGame(updatedResults);
        } else {
          setRoundIdx(nextIdx);
          setFeedbackBanner(null);
          setPhase("playing");
          engineRef.current?.setPaused(false);
          engineRef.current?.spawnDrop(durationForRound(nextIdx, false));
          audioRef.current?.playSpawn();
        }
      }, FEEDBACK_AUTO_ADVANCE_MS);
    },
    [finishGame, finishStormRush]
  );

  const handleEngineOutcomeRef = useRef(handleEngineOutcome);
  handleEngineOutcomeRef.current = handleEngineOutcome;

  const themeRef = useRef(preferences.theme);
  themeRef.current = preferences.theme;

  const soundMutedRef = useRef(soundMuted);
  soundMutedRef.current = soundMuted;

  // Mount & run the persistent 60fps Canvas Physics Engine ONCE per modal open
  // (NEVER tear down on React state/phase/theme re-renders!)
  useEffect(() => {
    if (!open) {
      if (autoAdvanceTimerRef.current !== null) {
        window.clearTimeout(autoAdvanceTimerRef.current);
        autoAdvanceTimerRef.current = null;
      }
      audioRef.current?.destroy();
      audioRef.current = null;
      engineRef.current?.destroy();
      engineRef.current = null;
      return;
    }

    const canvas = canvasRef.current;
    if (!canvas) return;

    const audio = new CatchTheDropAudioEngine(soundMutedRef.current);
    audioRef.current = audio;

    const engine = new CatchTheDropCanvasEngine(canvas, {
      onRoundResolved: (outcome) => handleEngineOutcomeRef.current(outcome),
      onDropGrab: () => CatchTheDropHaptics.grab(),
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
    engine.setThemeMode(themeRef.current);
    engine.start();

    const onResize = () => engine.resize();
    window.addEventListener("resize", onResize);

    return () => {
      window.removeEventListener("resize", onResize);
      if (autoAdvanceTimerRef.current !== null) {
        window.clearTimeout(autoAdvanceTimerRef.current);
        autoAdvanceTimerRef.current = null;
      }
      audio.destroy();
      audioRef.current = null;
      engine.destroy();
      engineRef.current = null;
    };
  }, [open]);

  useEffect(() => {
    engineRef.current?.setThemeMode(preferences.theme);
  }, [preferences.theme]);

  // Hydrate game state from TanStack Query cache on open
  useEffect(() => {
    if (!open) {
      initializedOpenRef.current = false;
      return;
    }
    if (!gameData) return;

    const today = gameData.edition_date;
    const loadedRounds = gameData.rounds || [];
    const loadedRush =
      Array.isArray(gameData.rush_rounds) && gameData.rush_rounds.length > 0
        ? gameData.rush_rounds
        : loadedRounds;
    setEditionDate(today);
    setRounds(loadedRounds);
    setRushRounds(loadedRush);
    setReadsToday(readTodayStoryReads(today).length);
    setLeaderboard(gameData.leaderboard || []);

    const local = readLocalStats(today);
    const merged: DailyGameStats =
      gameData.stats.gamesPlayed >= local.gamesPlayed
        ? {
            ...gameData.stats,
            completedQuests: Array.from(
              new Set([
                ...(gameData.stats.completedQuests ?? []),
                ...(local.completedQuests ?? []),
              ])
            ),
            todayBonusXp: Math.max(
              gameData.stats.todayBonusXp ?? 0,
              local.todayBonusXp ?? 0
            ),
          }
        : local;
    setStats(merged);

    if (initializedOpenRef.current) return;
    initializedOpenRef.current = true;

    const total = loadedRounds.length || 6;
    if (merged.playedToday && merged.todayResults.length > 0) {
      saveSameDayProgress(null);
      setResults(merged.todayResults);
      const todayXp = calculateRunXp(merged.todayScore ?? 0, total);
      setEarnedXp(todayXp);
      setXpRollTarget({
        from: Math.max(0, merged.totalXp - todayXp),
        to: merged.totalXp,
        playSound: true,
      });
      setSummaryTab("victory");
      setPhase("summary");
      const sc = merged.todayResults.filter(Boolean).length;
      const isFull = total > 0 && sc >= total;
      engineRef.current?.setIdleMode(isFull ? 0.96 : 0.34 + (sc / total) * 0.56);
      engineRef.current?.setFullGlassOverflow(isFull);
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

    setGameMode("daily");
    setRushBanner(null);
    setRoundIdx(nextIdx);
    setResults(nextResults);
    setFeedbackBanner(null);
    setEvolutionBanner(null);
    setXpRollTarget(null);
    setPhase("playing");
    setShowTutorial(!tutorialAlreadySeen);

    const total = rounds.length || 6;
    const correctSoFar = nextResults.filter(Boolean).length;
    audioRef.current?.unlock();
    engineRef.current?.setFullGlassOverflow(false);
    engineRef.current?.setFillRatio(0.2 + (correctSoFar / total) * 0.72);
    engineRef.current?.setPaused(!tutorialAlreadySeen);
    engineRef.current?.spawnDrop(durationForRound(nextIdx, false));
    if (tutorialAlreadySeen) {
      audioRef.current?.startMusic();
      audioRef.current?.playSpawn();
    }
  };

  const startStormRush = () => {
    const rushPool = rushRounds.length > 0 ? rushRounds : rounds;
    if (rushPool.length === 0) return;
    setGameMode("rush");
    setRushLives(STORM_RUSH_LIVES);
    setRushResults([]);
    setRushBanner(null);
    setRoundIdx(0);
    setFeedbackBanner(null);
    setEvolutionBanner(null);
    setShowTutorial(false);
    setPhase("playing");
    audioRef.current?.unlock();
    engineRef.current?.setFullGlassOverflow(false);
    engineRef.current?.setFillRatio(0.2);
    engineRef.current?.setPaused(false);
    engineRef.current?.spawnDrop(durationForRound(0, true));
    audioRef.current?.startMusic();
    audioRef.current?.playSpawn();
  };

  const dismissTutorial = () => {
    try {
      window.localStorage.setItem(TUTORIAL_SEEN_KEY, "1");
    } catch {
      // Ignore storage errors
    }
    setShowTutorial(false);
    engineRef.current?.setPaused(false);
    if (phase === "playing") {
      audioRef.current?.startMusic();
      audioRef.current?.playSpawn();
    }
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
  const baseXpForBar = xpRollTarget ? xpRollTarget.from : stats.totalXp;
  const baseLadderPct = getVisualLadderPct(baseXpForBar);
  const animatedLadderPct = getVisualLadderPct(displayedXp);
  const xpGainedDisplay = Math.max(0, displayedXp - baseXpForBar);
  const openRankPreview = (tier: DropRankTier) => {
    audioRef.current?.unlock();
    audioRef.current?.playAvatarPreview();
    CatchTheDropHaptics.wheelTick();
    setPreviewRank(tier);
  };
  const activeRounds = gameMode === "rush" ? rushRounds : rounds;
  const activeResults = gameMode === "rush" ? rushResults : results;
  const currentRound = activeRounds[roundIdx] ?? null;
  const totalCount = rounds.length || results.length || 6;
  const correctSoFar = results.filter(Boolean).length;
  const activeTotalCount = activeRounds.length || (gameMode === "rush" ? 10 : 6);
  const activeCorrectSoFar = activeResults.filter(Boolean).length;
  const missedCount = Math.max(0, results.length - correctSoFar);
  const glassFillPct =
    activeTotalCount > 0
      ? Math.min(100, Math.round((activeCorrectSoFar / activeTotalCount) * 100))
      : 0;
  const canResumeToday =
    phase === "intro" && results.length > 0 && roundIdx < rounds.length;

  const storyWheelItems: StoryWheelItem[] = useMemo(() => {
    return rounds
      .map((round, idx) => ({
        round,
        wasMissed: idx < results.length ? !results[idx] : false,
      }))
      .filter((item) => item.round.is_real);
  }, [rounds, results]);

  const glassCopy = getGlassCompletionMessage(correctSoFar, totalCount);
  const stormIdentitySentence = getStormIdentitySentence({
    current: rankInfo.current,
    next: rankInfo.next,
    totalXp: stats.totalXp,
    xpToNext: rankInfo.xpToNext,
  });

  const handleReadFromWheel = (dropId: string) => {
    const updatedReads = recordTodayStoryRead(editionDate, dropId);
    setReadsToday(updatedReads.length);
    if (
      updatedReads.length >= 2 &&
      !(stats.completedQuests ?? []).includes("read_2")
    ) {
      void claimQuestBonus("read_2");
    }
    if (onJumpToDrop) {
      onJumpToDrop(dropId);
      onClose();
    } else if (typeof window !== "undefined") {
      window.location.href = `/drop/${dropId}`;
    }
  };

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
    let sharedOk = false;
    try {
      if (navigator.share) {
        await navigator.share({
          title: "Daily Drop — Catch the Drop",
          text,
        });
        sharedOk = true;
      } else {
        await navigator.clipboard.writeText(text);
        setCopiedShare(true);
        setTimeout(() => setCopiedShare(false), 2000);
        sharedOk = true;
      }
    } catch {
      // Dismissed share sheet
    }
    if (sharedOk && !(stats.completedQuests ?? []).includes("share_score")) {
      void claimQuestBonus("share_score");
    }
  };

  if (!open) return null;

  const stageBgClass = isLight
    ? "bg-gradient-to-b from-[#F0F9FF] via-[#E0F2FE] to-[#DBEAFE] text-slate-900"
    : isAmoled
    ? "bg-black text-white"
    : "bg-gradient-to-b from-[#061021] via-[#0A172E] to-[#050C1B] text-white";

  const hudSurfaceClass = isLight
    ? "border-sky-200/90 bg-white/80 text-slate-900 shadow-sm"
    : isAmoled
    ? "border-white/15 bg-zinc-950/85 text-white"
    : "border-white/15 bg-white/[0.08] text-white";

  const cardSurfaceClass = isLight
    ? "border-sky-200/80 bg-white/85 text-slate-900 shadow-[0_12px_36px_rgba(14,165,233,0.14)]"
    : isAmoled
    ? "border-white/15 bg-[#0A0D14]/90 text-white shadow-[0_12px_40px_rgba(0,0,0,0.6)]"
    : "border-white/15 bg-[#0E1E3A]/80 text-white shadow-[0_12px_40px_rgba(0,0,0,0.4)]";

  const pillSurfaceClass = isLight
    ? "border-sky-300/80 bg-white/90 text-slate-900 shadow-[0_10px_28px_rgba(14,165,233,0.18)]"
    : isAmoled
    ? "border-cyan-400/40 bg-zinc-950/90 text-white shadow-[0_10px_28px_rgba(0,0,0,0.65)]"
    : "border-sky-400/35 bg-[#0F1F3D]/80 text-white shadow-[0_10px_28px_rgba(0,0,0,0.45)]";

  const mutedTextClass = isLight ? "text-slate-600" : "text-slate-300";
  const subtleTextClass = isLight ? "text-slate-500" : "text-slate-400";

  const renderLeaderboard = () => (
    <div className="space-y-2">
      <div className="flex items-center justify-between px-1">
        <span className={`text-xs font-bold ${isLight ? "text-slate-800" : "text-slate-200"}`}>
          🏆 Top 10 Global Players
        </span>
        <span className={`font-mono text-[10px] ${subtleTextClass}`}>
          +5 XP/day · +1 Perfect · -2 Missed
        </span>
      </div>
      {leaderboard.length === 0 ? (
        <div
          className={`rounded-2xl border p-6 text-center text-xs ${
            isLight
              ? "border-slate-200 bg-slate-50 text-slate-500"
              : "border-white/10 bg-white/[0.04] text-slate-400"
          }`}
        >
          Finish today&apos;s drop while signed in to claim #1 on the leaderboard!
        </div>
      ) : (
        leaderboard.map((entry, idx) => {
          const entryRank = getPlayerRank(entry.total_xp).current;
          const medal =
            idx === 0 ? "🥇" : idx === 1 ? "🥈" : idx === 2 ? "🥉" : `#${idx + 1}`;
          const showMoveBadge = entry.is_me && leaderboardDelta;
          return (
            <div
              key={entry.user_id}
              style={{ animationDelay: `${Math.min(idx * 45, 360)}ms` }}
              className={`animate-dd-rank-row flex items-center justify-between gap-2.5 rounded-2xl border px-3 py-2.5 transition-all ${
                entry.is_me
                  ? isLight
                    ? "border-sky-400/80 bg-sky-50 shadow-[0_4px_14px_rgba(14,165,233,0.16)]"
                    : "border-cyan-400/55 bg-cyan-500/15 shadow-[0_4px_18px_rgba(34,211,238,0.16)]"
                  : isLight
                  ? "border-slate-200/80 bg-white/80"
                  : "border-white/10 bg-white/[0.04]"
              }`}
            >
              <div className="flex min-w-0 items-center gap-2.5">
                <span
                  className={`w-7 text-center font-mono text-xs font-extrabold ${
                    isLight ? "text-sky-700" : "text-cyan-200"
                  }`}
                >
                  {medal}
                </span>
                <StormAvatar
                  rankId={entryRank.id}
                  size={34}
                  animate={Boolean(entry.is_me)}
                  showAura={Boolean(entry.is_me)}
                />
                <div className="min-w-0">
                  <div className="flex flex-wrap items-center gap-1">
                    <p className={`truncate text-xs font-bold ${isLight ? "text-slate-900" : "text-white"}`}>
                      {entry.display_name}
                    </p>
                    {entry.is_me && (
                      <span
                        className={`rounded-full px-1.5 py-0.5 text-[9px] font-bold ${
                          isLight
                            ? "bg-sky-100 text-sky-700"
                            : "bg-cyan-400/20 text-cyan-200"
                        }`}
                      >
                        You
                      </span>
                    )}
                    {showMoveBadge && leaderboardDelta.delta > 0 && (
                      <span className="inline-flex items-center gap-0.5 rounded-full bg-emerald-500/20 px-1.5 py-0.5 text-[9px] font-extrabold text-emerald-400">
                        <TrendingUp className="h-2.5 w-2.5" />
                        +{leaderboardDelta.delta}
                      </span>
                    )}
                    {showMoveBadge && leaderboardDelta.delta < 0 && (
                      <span className="inline-flex items-center gap-0.5 rounded-full bg-rose-500/20 px-1.5 py-0.5 text-[9px] font-extrabold text-rose-400">
                        <TrendingDown className="h-2.5 w-2.5" />
                        {leaderboardDelta.delta}
                      </span>
                    )}
                    {showMoveBadge && leaderboardDelta.isNew && (
                      <span className="inline-flex items-center gap-0.5 rounded-full bg-amber-400/25 px-1.5 py-0.5 text-[9px] font-extrabold text-amber-300">
                        <Sparkles className="h-2.5 w-2.5" />
                        NEW
                      </span>
                    )}
                  </div>
                  <p className={`text-[10.5px] ${subtleTextClass}`}>
                    {entryRank.name} · 🔥 {entry.streak}d
                  </p>
                </div>
              </div>
              <span
                className={`shrink-0 rounded-full border px-2.5 py-1 font-mono text-[11px] font-bold ${
                  isLight
                    ? "border-sky-200 bg-sky-50 text-sky-700"
                    : "border-sky-400/30 bg-sky-500/15 text-sky-200"
                }`}
              >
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
      className={`fixed inset-0 z-50 flex h-dvh w-screen flex-col overflow-hidden transition-colors ${stageBgClass}`}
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
            <div
              className={`mx-auto max-w-[350px] rounded-2xl border px-4 py-2.5 text-center backdrop-blur-xl ${pillSurfaceClass}`}
            >
              <p
                className={`text-[13.5px] font-bold leading-snug ${
                  isLight ? "text-slate-900" : "text-white"
                }`}
              >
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
                  ? isLight
                    ? "text-sky-600 drop-shadow-[0_4px_16px_rgba(14,165,233,0.45)]"
                    : "text-cyan-300 drop-shadow-[0_0_22px_rgba(56,189,248,0.9)]"
                  : feedbackBanner.tone === "burst"
                  ? isLight
                    ? "text-indigo-700 drop-shadow-[0_4px_16px_rgba(99,102,241,0.45)]"
                    : "text-white drop-shadow-[0_0_22px_rgba(244,114,182,0.95)]"
                  : isLight
                  ? "text-rose-600 drop-shadow-[0_4px_14px_rgba(244,63,94,0.35)]"
                  : "text-rose-300 drop-shadow-[0_0_18px_rgba(251,113,133,0.8)]"
              }`}
            >
              {feedbackBanner.label}
            </p>
          </div>
        )}

        {/* 4. VIDEO-MATCHED FROSTED GLASS TOP HUD BAR */}
        <div className="pointer-events-auto relative z-30 flex items-center justify-between gap-2 px-3.5 pt-3.5">
          <div
            className={`flex flex-1 items-center justify-between gap-2 rounded-2xl border px-3 py-2 backdrop-blur-xl ${hudSurfaceClass}`}
          >
            <div
              className={`flex items-center gap-1 rounded-full px-2 py-0.5 ${
                isLight ? "bg-amber-50 border border-amber-200" : "bg-white/10"
              }`}
            >
              <Flame className="h-3.5 w-3.5 fill-amber-400 text-amber-500 drop-shadow-[0_0_6px_rgba(251,191,36,0.65)]" />
              <span
                className={`font-mono text-xs font-extrabold ${
                  isLight ? "text-amber-900" : "text-white"
                }`}
              >
                {stats.streak}
              </span>
            </div>

            <div className="flex items-center gap-1">
              {(activeRounds.length > 0
                ? activeRounds
                : Array.from({ length: 6 })
              ).map((_, i) => {
                const pipState =
                  i < activeResults.length
                    ? activeResults[i]
                      ? "filled"
                      : "missed"
                    : "pending";
                return (
                  <TeardropGlyph
                    key={i}
                    state={pipState}
                    size={gameMode === "rush" ? 10 : 13}
                  />
                );
              })}
            </div>

            <span
              className={`inline-flex items-center gap-1.5 truncate text-xs font-bold ${
                isLight ? "text-slate-800" : "text-slate-100"
              }`}
            >
              <StormAvatar
                rankId={rankInfo.current.id}
                size={22}
                animate={false}
                showAura={false}
              />
              <span>{rankInfo.current.name}</span>
            </span>
          </div>

          <button
            type="button"
            onClick={toggleSound}
            aria-label={soundMuted ? "Unmute game sound" : "Mute game sound"}
            title={soundMuted ? "Sound Off" : "Sound On"}
            className={`flex h-9 w-9 shrink-0 items-center justify-center rounded-full border backdrop-blur-xl transition active:scale-95 ${
              isLight
                ? "border-sky-200 bg-white/85 text-slate-700 hover:bg-white"
                : isAmoled
                ? "border-white/15 bg-zinc-950/90 text-slate-200 hover:bg-zinc-900"
                : "border-white/15 bg-white/[0.08] text-slate-200 hover:bg-white/15"
            }`}
          >
            {soundMuted ? (
              <VolumeX className="h-4 w-4 opacity-70" />
            ) : (
              <Volume2 className="h-4 w-4 text-sky-400" />
            )}
          </button>

          <button
            type="button"
            onClick={onClose}
            aria-label="Close Catch the Drop"
            className={`flex h-9 w-9 shrink-0 items-center justify-center rounded-full border backdrop-blur-xl transition active:scale-95 ${
              isLight
                ? "border-sky-200 bg-white/85 text-slate-700 hover:bg-white"
                : isAmoled
                ? "border-white/15 bg-zinc-950/90 text-slate-200 hover:bg-zinc-900"
                : "border-white/15 bg-white/[0.08] text-slate-200 hover:bg-white/15"
            }`}
          >
            <X className="h-4 w-4" />
          </button>
        </div>

        {/* 4b. LIVE RISING GLASS LEVEL / STORM RUSH HEARTS PILL DURING PLAY */}
        {(phase === "playing" || phase === "feedback") && (
          <div className="pointer-events-none relative z-20 mt-2 flex justify-center">
            {gameMode === "rush" ? (
              <span
                className={`inline-flex items-center gap-2 rounded-full border px-3 py-0.5 text-[10.5px] font-extrabold backdrop-blur-md ${
                  isLight
                    ? "border-amber-300 bg-amber-50/90 text-amber-800"
                    : "border-amber-400/45 bg-amber-500/20 text-amber-200"
                }`}
              >
                <span>⚡ Storm Rush</span>
                <span>
                  {"❤️".repeat(rushLives)}
                  {"🖤".repeat(Math.max(0, STORM_RUSH_LIVES - rushLives))}
                </span>
                <span>
                  {activeResults.length}/{activeTotalCount}
                </span>
              </span>
            ) : (
              <span
                className={`inline-flex items-center gap-1.5 rounded-full border px-2.5 py-0.5 text-[10.5px] font-extrabold backdrop-blur-md transition-all ${
                  glassFillPct === 100
                    ? "border-amber-300/60 bg-amber-400/20 text-amber-200"
                    : isLight
                    ? "border-sky-200 bg-white/75 text-sky-800"
                    : "border-white/15 bg-white/10 text-cyan-200"
                }`}
              >
                💧 Glass {glassFillPct}% {glassFillPct === 100 ? "Full!" : ""}
              </span>
            )}
          </div>
        )}

        {/* 5. OVERLAYS ABOVE THE PERMANENTLY FIXED BOTTOM CRYSTAL GLASS */}
        {loading ? (
          <div className="relative z-20 flex flex-1 flex-col items-center justify-center pb-28 text-center">
            <Loader2 className="h-7 w-7 animate-spin text-sky-500" />
            <p className={`mt-3 text-xs font-semibold ${mutedTextClass}`}>
              Distilling today&apos;s droplets...
            </p>
          </div>
        ) : rounds.length === 0 ? (
          <div className="relative z-20 flex flex-1 flex-col items-center justify-center px-6 pb-28 text-center">
            <p className="text-sm font-bold">
              Today&apos;s drops aren&apos;t ready yet.
            </p>
            <p className={`mt-1 text-xs ${subtleTextClass}`}>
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
                    ? isLight
                      ? "bg-sky-600 text-white shadow-sm"
                      : "bg-white/15 text-white"
                    : isLight
                    ? "text-slate-600 hover:text-slate-900"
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
                    ? isLight
                      ? "bg-sky-600 text-white shadow-sm"
                      : "bg-white/15 text-white"
                    : isLight
                    ? "text-slate-600 hover:text-slate-900"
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
                className={`inline-flex items-center gap-1 rounded-full px-3 py-1 text-xs font-bold transition ${
                  isLight
                    ? "text-sky-700 hover:bg-white/60"
                    : "text-sky-200 hover:bg-white/10"
                }`}
              >
                <HelpCircle className="h-3.5 w-3.5" />
                Guide
              </button>
            </div>

            {summaryTab === "leaderboard" ? (
              <div className={`rounded-[24px] border p-4 backdrop-blur-xl ${cardSurfaceClass}`}>
                {renderLeaderboard()}
              </div>
            ) : (
              <>
                <div className={`rounded-[26px] border p-5 text-center backdrop-blur-xl ${cardSurfaceClass}`}>
                  {/* Animated Living 3D Storm Mascot Avatar */}
                  <div className="mb-3 flex flex-col items-center">
                    <StormAvatar rankId={rankInfo.current.id} size={86} animate showAura />
                    <span
                      className={`mt-2.5 inline-flex items-center gap-1.5 rounded-full border px-3 py-0.5 text-[10.5px] font-extrabold tracking-tight ${
                        isLight
                          ? "border-sky-200 bg-sky-50 text-sky-800"
                          : "border-cyan-400/35 bg-cyan-500/15 text-cyan-200"
                      }`}
                    >
                      <span>{rankInfo.current.name} · {stats.totalXp} XP</span>
                      {rankInfo.next && (
                        <span className={subtleTextClass}>→ {rankInfo.next.name}</span>
                      )}
                    </span>
                  </div>

                  <h2 className="text-xl font-extrabold tracking-tight">
                    Catch the Drop
                  </h2>
                  <p className={`mt-1.5 text-[12px] font-semibold leading-relaxed ${isLight ? "text-slate-700" : "text-slate-200"}`}>
                    {stormIdentitySentence}
                  </p>
                  <p className={`mt-2 text-xs leading-relaxed ${mutedTextClass}`}>
                    <strong>Pull Down ↓</strong> into the glass for{" "}
                    <span className={isLight ? "font-bold text-emerald-700" : "text-emerald-300"}>
                      Real News
                    </span>{" "}
                    · <strong>Swipe Across ↔</strong> to pop{" "}
                    <span className={isLight ? "font-bold text-sky-700" : "text-sky-300"}>
                      Fake Drops
                    </span>
                  </p>
                  <div className="mt-3 flex flex-wrap items-center justify-center gap-1.5 text-[10.5px] font-semibold">
                    <span
                      className={`rounded-full border px-2.5 py-0.5 ${
                        isLight
                          ? "border-emerald-200 bg-emerald-50 text-emerald-700"
                          : "border-emerald-400/30 bg-emerald-500/15 text-emerald-200"
                      }`}
                    >
                      +5 XP Daily
                    </span>
                    <span
                      className={`rounded-full border px-2.5 py-0.5 ${
                        isLight
                          ? "border-sky-200 bg-sky-50 text-sky-700"
                          : "border-sky-400/30 bg-sky-500/15 text-sky-200"
                      }`}
                    >
                      +1 XP All Correct
                    </span>
                    <span
                      className={`rounded-full border px-2.5 py-0.5 ${
                        isLight
                          ? "border-rose-200 bg-rose-50 text-rose-700"
                          : "border-rose-400/30 bg-rose-500/15 text-rose-200"
                      }`}
                    >
                      -2 XP Missed Day
                    </span>
                  </div>

                  {/* Single-Track Storm Evolution Bar */}
                  <div className="mt-4">
                    <div className={`flex items-center justify-between text-[11px] font-bold ${isLight ? "text-slate-800" : "text-slate-200"}`}>
                      <span>
                        {rankInfo.current.emoji} {rankInfo.current.name} (
                        {stats.totalXp} XP)
                      </span>
                      <span className={subtleTextClass}>
                        {rankInfo.next
                          ? `${rankInfo.xpToNext} XP → ${rankInfo.next.emoji} ${rankInfo.next.name}`
                          : "🌀 Apex Storm"}
                      </span>
                    </div>
                    <div
                      className={`relative mt-2 h-2 w-full rounded-full ${
                        isLight ? "bg-slate-200" : "bg-white/15"
                      }`}
                    >
                      <div
                        className="h-full rounded-full bg-gradient-to-r from-sky-500 via-cyan-400 to-indigo-400 shadow-[0_0_10px_rgba(56,189,248,0.65)] transition-all duration-500"
                        style={{ width: `${rankInfo.overallProgressPct}%` }}
                      />
                    </div>
                    <div className={`mt-2 grid grid-cols-5 gap-1 text-[9px] font-medium ${subtleTextClass}`}>
                      {DROP_RANK_TIERS.map((tier) => {
                        const isCurrent = tier.id === rankInfo.current.id;
                        const isApex = tier.id === "hurricane";
                        return (
                          <button
                            key={tier.id}
                            type="button"
                            onClick={() => openRankPreview(tier)}
                            className={`flex flex-col items-center rounded-xl py-1 leading-tight transition hover:bg-sky-500/10 active:scale-95 ${
                              isCurrent
                                ? isLight
                                  ? "font-extrabold text-sky-700"
                                  : "font-extrabold text-cyan-200"
                                : isApex
                                ? isLight
                                  ? "font-semibold text-indigo-600"
                                  : "font-semibold text-indigo-300"
                                : ""
                            }`}
                          >
                            <span className="text-xs">{tier.emoji}</span>
                            <span className="mt-0.5 truncate">{tier.name}</span>
                          </button>
                        );
                      })}
                    </div>
                    <p className={`mt-1 text-[9.5px] font-medium ${subtleTextClass}`}>
                      Tap any Storm Rank above to preview its avatar
                    </p>
                  </div>
                </div>

                <button
                  type="button"
                  onClick={() => startOrResumeRun(false)}
                  className="w-full rounded-full bg-gradient-to-r from-emerald-400 via-teal-400 to-cyan-400 py-3.5 text-sm font-extrabold text-slate-950 shadow-[0_8px_28px_rgba(16,185,129,0.35)] transition hover:brightness-105 active:scale-[0.98]"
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
              <h2 className="text-2xl font-extrabold tracking-tight">
                {correctSoFar === (rounds.length || results.length)
                  ? "Victory"
                  : "Daily Complete"}
              </h2>
              <div
                className={`mt-2 inline-flex rounded-full border p-0.5 text-[11px] font-bold ${
                  isLight
                    ? "border-sky-200 bg-white/80"
                    : "border-white/15 bg-white/[0.06]"
                }`}
              >
                <button
                  type="button"
                  onClick={() => setSummaryTab("victory")}
                  className={`rounded-full px-3 py-1 transition ${
                    summaryTab === "victory"
                      ? isLight
                        ? "bg-sky-600 text-white"
                        : "bg-white/15 text-white"
                      : subtleTextClass
                  }`}
                >
                  Score
                </button>
                <button
                  type="button"
                  onClick={() => setSummaryTab("leaderboard")}
                  className={`inline-flex items-center gap-1 rounded-full px-3 py-1 transition ${
                    summaryTab === "leaderboard"
                      ? isLight
                        ? "bg-sky-600 text-white"
                        : "bg-white/15 text-white"
                      : subtleTextClass
                  }`}
                >
                  <Trophy className="h-3 w-3 text-amber-400" />
                  Top 10
                </button>
              </div>
            </div>

            {summaryTab === "victory" ? (
              <div className="space-y-3">
                <div className={`rounded-[26px] border p-5 text-center backdrop-blur-2xl ${cardSurfaceClass}`}>
                  {/* Animated Mascot + Floating +XP Roll-Up */}
                  <div className="mb-3 flex flex-col items-center">
                    <StormAvatar rankId={rankInfo.current.id} size={82} animate showAura />
                    <div className="animate-dd-xp-pop mt-2 inline-flex items-center rounded-full bg-gradient-to-r from-emerald-400 via-teal-400 to-cyan-400 px-3 py-0.5 text-[11px] font-black text-slate-950 shadow-md">
                      <span>
                        +{earnedXp} XP{" "}
                        {earnedXp > 5 ? "· Perfect Bonus!" : "· Daily Complete"}
                      </span>
                    </div>
                  </div>

                  {/* Poetic Glass Fill Message */}
                  <p
                    className={`text-sm font-black tracking-tight ${
                      glassCopy.tone === "full"
                        ? isLight
                          ? "text-amber-600"
                          : "text-amber-300"
                        : isLight
                        ? "text-sky-800"
                        : "text-cyan-200"
                    }`}
                  >
                    {glassCopy.title}
                  </p>
                  <p className={`mt-1 text-[11.5px] leading-relaxed ${mutedTextClass}`}>
                    {glassCopy.body}
                  </p>

                  <div className="mt-3 flex items-center justify-center gap-2">
                    {results.map((ok, i) => (
                      <TeardropGlyph
                        key={i}
                        state={ok ? "filled" : "missed"}
                        size={19}
                      />
                    ))}
                  </div>

                  <p className="mt-1.5 font-mono text-xl font-black tracking-tight">
                    {correctSoFar}/{totalCount} Drops · {displayedXp} XP
                  </p>

                  <div className="mt-3.5">
                    {/* Live RPG XP Equation: earlier y XP + x XP -> (y + x) XP */}
                    <div className="mb-1.5 flex items-center justify-between text-[10.5px] font-extrabold">
                      <span className={subtleTextClass}>
                        Before: {baseXpForBar} XP
                      </span>
                      <span
                        className={`inline-flex items-center gap-1 rounded-full px-2 py-0.5 font-mono transition-transform ${
                          xpAnimating ? "scale-110" : "scale-100"
                        } ${
                          isLight
                            ? "bg-emerald-100 text-emerald-700"
                            : "bg-emerald-500/20 text-emerald-300"
                        }`}
                      >
                        +{xpGainedDisplay} XP → {displayedXp} XP
                      </span>
                    </div>

                    <div className={`relative h-2.5 w-full overflow-hidden rounded-full ${isLight ? "bg-slate-200" : "bg-white/15"}`}>
                      {/* Animated newly added growth surge (y -> y + x) */}
                      <div
                        className={`absolute inset-y-0 left-0 rounded-full bg-gradient-to-r from-sky-500 via-emerald-400 to-cyan-300 shadow-[0_0_14px_rgba(52,211,153,0.85)] transition-all duration-200 ${
                          xpAnimating ? "animate-dd-xp-surge" : ""
                        }`}
                        style={{ width: `${animatedLadderPct.toFixed(2)}%` }}
                      />
                      {/* Previous base XP fill (y) so the newly added +x segment visibly glows ahead of it */}
                      <div
                        className="absolute inset-y-0 left-0 rounded-full bg-gradient-to-r from-sky-600 to-sky-400"
                        style={{
                          width: `${Math.min(baseLadderPct, animatedLadderPct).toFixed(2)}%`,
                        }}
                      />
                      <span
                        className={`absolute top-1/2 h-3.5 w-3.5 -translate-x-1/2 -translate-y-1/2 rounded-full transition-all duration-200 ${
                          isLight
                            ? "border-2 border-emerald-500 bg-white shadow"
                            : "bg-white shadow-[0_0_12px_#34d399]"
                        }`}
                        style={{ left: `${Math.max(1.5, animatedLadderPct).toFixed(2)}%` }}
                      />
                    </div>
                    <div className={`mt-2 grid grid-cols-5 gap-1 text-[9px] font-semibold ${subtleTextClass}`}>
                      {DROP_RANK_TIERS.map((tier) => {
                        const isCurrent = tier.id === rankInfo.current.id;
                        const isApex = tier.id === "hurricane";
                        return (
                          <button
                            key={tier.id}
                            type="button"
                            onClick={() => openRankPreview(tier)}
                            className={`flex flex-col items-center rounded-xl py-1 leading-tight transition hover:bg-sky-500/10 active:scale-95 ${
                              isCurrent
                                ? isLight
                                  ? "font-extrabold text-slate-900"
                                  : "font-extrabold text-white"
                                : isApex
                                ? isLight
                                  ? "text-indigo-600"
                                  : "text-indigo-300"
                                : ""
                            }`}
                          >
                            <span className="text-xs">{tier.emoji}</span>
                            <span className="mt-0.5 truncate">{tier.name}</span>
                          </button>
                        );
                      })}
                    </div>
                    <p className={`mt-1 text-[9.5px] font-medium ${subtleTextClass}`}>
                      Tap Rainmaker, Hailstorm, Cloudburst or Hurricane to preview!
                    </p>
                    <p className={`mt-1.5 text-[11px] font-semibold leading-snug ${isLight ? "text-slate-700" : "text-slate-200"}`}>
                      {stormIdentitySentence}
                    </p>
                  </div>

                  <div className="mt-4 flex items-center justify-center gap-2">
                    <button
                      type="button"
                      onClick={() => void handleShareScore()}
                      className={`inline-flex items-center justify-center gap-1.5 rounded-full border px-5 py-2.5 text-xs font-bold backdrop-blur-md transition active:scale-95 ${
                        isLight
                          ? "border-slate-900 bg-slate-900 text-white hover:bg-slate-800"
                          : "border-white/25 bg-white/15 text-white hover:bg-white/25"
                      }`}
                    >
                      {copiedShare ? (
                        <>
                          <Check className="h-3.5 w-3.5 text-emerald-400" />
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
                      className={`rounded-full border px-4 py-2.5 text-xs font-semibold transition ${
                        isLight
                          ? "border-slate-300 bg-white text-slate-700 hover:bg-slate-50"
                          : "border-white/15 bg-white/[0.05] text-slate-300 hover:bg-white/10"
                      }`}
                    >
                      Replay
                    </button>
                  </div>
                </div>

                {/* Storm Rush Result Banner (1 XP per correct drop, up to +10 XP/day) */}
                {rushBanner && (
                  <div
                    className={`rounded-[22px] border p-3.5 text-center backdrop-blur-xl ${
                      rushBanner.bonusXp > 0 || rushBanner.won
                        ? isLight
                          ? "border-emerald-300 bg-emerald-50 text-emerald-900"
                          : "border-emerald-400/40 bg-emerald-500/15 text-emerald-100"
                        : isLight
                        ? "border-amber-300 bg-amber-50 text-amber-900"
                        : "border-amber-400/40 bg-amber-500/15 text-amber-100"
                    }`}
                  >
                    <p className="text-xs font-black">
                      {rushBanner.bonusXp > 0
                        ? `⚡ Storm Rush: ${rushBanner.survived}/${rushBanner.total} Correct · +${rushBanner.bonusXp} XP Added!`
                        : `⚡ Storm Rush: ${rushBanner.survived}/${rushBanner.total} Correct`}
                    </p>
                    {rushBanner.survived < rushBanner.total && (
                      <button
                        type="button"
                        onClick={startStormRush}
                        className="mt-2 rounded-full bg-gradient-to-r from-amber-400 to-orange-400 px-4 py-1 text-[11px] font-extrabold text-slate-950"
                      >
                        Retry to Earn Up to +10 XP
                      </button>
                    )}
                  </div>
                )}

                {/* Play More: Storm Rush (+10 XP) & Daily Quests (+5 XP) */}
                <div className={`rounded-[24px] border p-4 backdrop-blur-xl ${cardSurfaceClass}`}>
                  <DailyQuestsCard
                    completedQuests={stats.completedQuests ?? []}
                    readsToday={readsToday}
                    isLight={isLight}
                    canPlayRush={rushRounds.length > 0 || rounds.length > 0}
                    onStartStormRush={startStormRush}
                    onShareScore={() => void handleShareScore()}
                  />
                </div>

                {/* Interactive 3D Story Wheel directly below Victory if user missed drops or wants to browse */}
                {storyWheelItems.length > 0 && (
                  <div className={`rounded-[24px] border p-4 backdrop-blur-xl ${cardSurfaceClass}`}>
                    {missedCount > 0 && (
                      <p className={`mb-2 text-center text-xs font-bold ${isLight ? "text-amber-700" : "text-amber-200"}`}>
                        Oh, you missed {missedCount} {missedCount === 1 ? "drop" : "drops"} — let&apos;s spin &amp; read the real stories!
                      </p>
                    )}
                    <StoryWheel
                      items={storyWheelItems}
                      isLight={isLight}
                      isAmoled={isAmoled}
                      onTick={() => {
                        audioRef.current?.playWheelTick();
                        CatchTheDropHaptics.wheelTick();
                      }}
                      onReadDrop={handleReadFromWheel}
                      onFallbackClose={onClose}
                    />
                  </div>
                )}
              </div>
            ) : (
              <div className={`rounded-[24px] border p-4 backdrop-blur-xl ${cardSurfaceClass}`}>
                {renderLeaderboard()}
              </div>
            )}
          </div>
        ) : null}

        {/* 6. DAILY DROP INTERACTIVE GESTURE TUTORIAL OVERLAY */}
        {showTutorial && (
          <div
            className={`pointer-events-auto absolute inset-0 z-40 flex flex-col justify-between p-5 backdrop-blur-xl ${
              isLight
                ? "bg-[#F0F9FF]/96 text-slate-900"
                : isAmoled
                ? "bg-black/96 text-white"
                : "bg-[#050C1B]/95 text-white"
            }`}
          >
            <div className="flex items-center justify-between">
              <span className={`text-[11px] font-extrabold uppercase tracking-wider ${isLight ? "text-sky-700" : "text-sky-300"}`}>
                Daily Drop · Catch the Drop
              </span>
              <button
                type="button"
                onClick={dismissTutorial}
                aria-label="Close tutorial"
                className={`flex h-8 w-8 items-center justify-center rounded-full ${
                  isLight ? "bg-slate-200/80 text-slate-700" : "bg-white/10 text-slate-200"
                }`}
              >
                <X className="h-4 w-4" />
              </button>
            </div>

            <div className="space-y-3">
              <h3 className="text-center text-xl font-black">
                Pull Real Drops In. Pop Fake Drops Away.
              </h3>

              <div
                className={`rounded-2xl border p-3.5 ${
                  isLight
                    ? "border-emerald-200 bg-emerald-50/90"
                    : "border-emerald-400/35 bg-emerald-500/10"
                }`}
              >
                <div className="flex items-center gap-3">
                  <span
                    className={`flex h-10 w-10 shrink-0 items-center justify-center rounded-xl ${
                      isLight
                        ? "bg-emerald-100 text-emerald-700"
                        : "bg-emerald-400/20 text-emerald-300"
                    }`}
                  >
                    <ArrowDown className="h-5 w-5 stroke-[2.6]" />
                  </span>
                  <div>
                    <p className={`text-xs font-extrabold ${isLight ? "text-emerald-800" : "text-emerald-200"}`}>
                      Pull Down into Glass → Catch
                    </p>
                    <p className={`mt-0.5 text-[11.5px] leading-relaxed ${mutedTextClass}`}>
                      Real news? Pull the falling droplet straight down into the
                      fixed crystal glass!
                    </p>
                  </div>
                </div>
              </div>

              <div
                className={`rounded-2xl border p-3.5 ${
                  isLight
                    ? "border-sky-200 bg-sky-50/90"
                    : "border-sky-400/35 bg-sky-500/10"
                }`}
              >
                <div className="flex items-center gap-3">
                  <span
                    className={`flex h-10 w-10 shrink-0 items-center justify-center rounded-xl ${
                      isLight
                        ? "bg-sky-100 text-sky-700"
                        : "bg-sky-400/20 text-sky-300"
                    }`}
                  >
                    <Waves className="h-5 w-5 stroke-[2.4]" />
                  </span>
                  <div>
                    <p className={`text-xs font-extrabold ${isLight ? "text-sky-800" : "text-sky-200"}`}>
                      Swipe Across Drop → Pop &amp; Burst
                    </p>
                    <p className={`mt-0.5 text-[11.5px] leading-relaxed ${mutedTextClass}`}>
                      Fake myth? Swipe cleanly across the falling drop to pop it
                      into a sparkling water-mist ripple!
                    </p>
                  </div>
                </div>
              </div>

              <div
                className={`rounded-2xl border p-3.5 ${
                  isLight
                    ? "border-amber-200 bg-amber-50/90"
                    : "border-amber-400/35 bg-amber-500/10"
                }`}
              >
                <div className="flex items-center gap-3">
                  <span
                    className={`flex h-10 w-10 shrink-0 items-center justify-center rounded-xl ${
                      isLight
                        ? "bg-amber-100 text-amber-700"
                        : "bg-amber-400/20 text-amber-300"
                    }`}
                  >
                    <Timer className="h-5 w-5 stroke-[2.4]" />
                  </span>
                  <div>
                    <p className={`text-xs font-extrabold ${isLight ? "text-amber-800" : "text-amber-200"}`}>
                      Beat the Drop Speed
                    </p>
                    <p className={`mt-0.5 text-[11.5px] leading-relaxed ${mutedTextClass}`}>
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
              className="w-full rounded-full bg-gradient-to-r from-emerald-400 via-teal-400 to-cyan-400 py-3.5 text-sm font-extrabold text-slate-950 shadow-[0_8px_28px_rgba(16,185,129,0.35)] transition hover:brightness-105 active:scale-[0.98]"
            >
              Got it — Let&apos;s Play!
            </button>
          </div>
        )}
        {/* 7. STORM AVATAR PREVIEW MODAL (Clicking Dewdrop / Rainmaker / Hailstorm / Cloudburst / Hurricane) */}
        {previewRank && (
          <StormAvatarPreviewModal
            selectedRank={previewRank}
            playerXp={stats.totalXp}
            isLight={isLight}
            isAmoled={isAmoled}
            onSelectRank={(tier) => openRankPreview(tier)}
            onClose={() => setPreviewRank(null)}
          />
        )}

        {/* 8. STORM AVATAR EVOLUTION CEREMONY OVERLAY */}
        {evolutionBanner && (
          <StormEvolutionOverlay
            fromRank={evolutionBanner.from}
            toRank={evolutionBanner.to}
            newXp={evolutionBanner.newXp}
            isLight={isLight}
            isAmoled={isAmoled}
            onDismiss={() => setEvolutionBanner(null)}
          />
        )}
      </div>
    </div>
  );
}
