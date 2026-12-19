"use client";

import { useEffect, useState } from "react";
import { Sparkles } from "lucide-react";

import type { DropRankTier } from "@/lib/game-ranks";

export type StormRankId = DropRankTier["id"];

const RANK_AURA_STYLE: Record<
  StormRankId,
  { ring: string; glow: string; badgeBg: string }
> = {
  dewdrop: {
    ring: "conic-gradient(from 0deg, #38bdf8, #67e8f9, #bae6fd, #0284c7, #38bdf8)",
    glow: "0 0 24px rgba(56, 189, 248, 0.52)",
    badgeBg: "from-sky-400 to-cyan-400",
  },
  rainmaker: {
    ring: "conic-gradient(from 0deg, #22d3ee, #3b82f6, #7dd3fc, #06b6d4, #22d3ee)",
    glow: "0 0 26px rgba(34, 211, 238, 0.58)",
    badgeBg: "from-cyan-400 to-blue-500",
  },
  hailstorm: {
    ring: "conic-gradient(from 0deg, #818cf8, #38bdf8, #e0f2fe, #6366f1, #818cf8)",
    glow: "0 0 28px rgba(129, 140, 248, 0.62)",
    badgeBg: "from-indigo-400 to-sky-400",
  },
  cloudburst: {
    ring: "conic-gradient(from 0deg, #a855f7, #facc15, #38bdf8, #7c3aed, #a855f7)",
    glow: "0 0 30px rgba(168, 85, 247, 0.65)",
    badgeBg: "from-violet-500 to-amber-400",
  },
  hurricane: {
    ring: "conic-gradient(from 0deg, #ec4899, #a855f7, #f59e0b, #22d3ee, #ec4899)",
    glow: "0 0 34px rgba(236, 72, 153, 0.68)",
    badgeBg: "from-fuchsia-500 via-violet-500 to-amber-400",
  },
};

export function getStormAvatarSrc(rankId: StormRankId): string {
  return `/images/ranks/${rankId}.jpg`;
}

export function getStormIdentitySentence(params: {
  current: DropRankTier;
  next: DropRankTier | null;
  totalXp: number;
  xpToNext: number;
}): string {
  const { current, next, totalXp, xpToNext } = params;
  if (!next) {
    return `You are a legendary ${current.name} with ${totalXp} XP — keep playing daily to defend your storm!`;
  }
  return `You are a ${current.name} with ${totalXp} XP. Keep playing daily to become ${next.name} with ${xpToNext} XP more!`;
}

interface StormAvatarProps {
  rankId: StormRankId;
  size?: number;
  animate?: boolean;
  showAura?: boolean;
  className?: string;
}

export function StormAvatar({
  rankId,
  size = 76,
  animate = true,
  showAura = true,
  className = "",
}: StormAvatarProps) {
  const style = RANK_AURA_STYLE[rankId] ?? RANK_AURA_STYLE.dewdrop;
  const ringPad = Math.max(3, Math.round(size * 0.055));

  return (
    <div
      className={`relative inline-flex shrink-0 items-center justify-center rounded-full select-none ${
        animate ? "animate-dd-avatar-float" : ""
      } ${className}`}
      style={{
        width: size,
        height: size,
        boxShadow: showAura ? style.glow : undefined,
      }}
    >
      {showAura && (
        <span
          aria-hidden
          className="animate-dd-aura-spin pointer-events-none absolute inset-0 rounded-full opacity-95"
          style={{
            background: style.ring,
            padding: ringPad,
          }}
        />
      )}
      <div
        className="relative overflow-hidden rounded-full bg-[#081224]"
        style={{
          width: size - ringPad * 2,
          height: size - ringPad * 2,
        }}
      >
        <img
          src={getStormAvatarSrc(rankId)}
          alt={`${rankId} storm avatar`}
          className="h-full w-full object-cover"
          draggable={false}
        />
        <span
          aria-hidden
          className="pointer-events-none absolute inset-0 rounded-full ring-1 ring-inset ring-white/30"
        />
      </div>
    </div>
  );
}

interface StormEvolutionOverlayProps {
  fromRank: DropRankTier;
  toRank: DropRankTier;
  newXp: number;
  isLight: boolean;
  isAmoled: boolean;
  onDismiss: () => void;
}

export function StormEvolutionOverlay({
  fromRank,
  toRank,
  newXp,
  isLight,
  isAmoled,
  onDismiss,
}: StormEvolutionOverlayProps) {
  const [revealed, setRevealed] = useState(false);

  useEffect(() => {
    const timer = window.setTimeout(() => setRevealed(true), 680);
    return () => window.clearTimeout(timer);
  }, []);

  const badgeGradient =
    RANK_AURA_STYLE[toRank.id]?.badgeBg ?? "from-sky-400 to-cyan-400";

  return (
    <div
      className={`pointer-events-auto absolute inset-0 z-50 flex flex-col items-center justify-center p-6 text-center backdrop-blur-2xl ${
        isLight
          ? "bg-[#F0F9FF]/95 text-slate-900"
          : isAmoled
          ? "bg-black/95 text-white"
          : "bg-[#050C1B]/94 text-white"
      }`}
    >
      <div className="relative flex items-center justify-center">
        {/* Expanding elemental shockwaves */}
        <span
          aria-hidden
          className="animate-dd-ring pointer-events-none absolute h-36 w-36 rounded-full border-2 border-cyan-400/60"
        />
        <span
          aria-hidden
          className="animate-dd-ring pointer-events-none absolute h-44 w-44 rounded-full border border-violet-400/45"
          style={{ animationDelay: "0.35s" }}
        />

        <div
          key={revealed ? "new" : "old"}
          className={revealed ? "animate-dd-evolve-burst" : "scale-95 opacity-80 transition"}
        >
          <StormAvatar
            rankId={revealed ? toRank.id : fromRank.id}
            size={136}
            animate={revealed}
            showAura
          />
        </div>
      </div>

      <span
        className={`mt-5 inline-flex items-center gap-1.5 rounded-full bg-gradient-to-r px-3.5 py-1 text-[11px] font-black uppercase tracking-wider text-slate-950 shadow-lg ${badgeGradient}`}
      >
        <Sparkles className="h-3.5 w-3.5" />
        Storm Evolved!
      </span>

      <h3 className="mt-3 text-2xl font-black tracking-tight">
        {fromRank.name} → {toRank.name}
      </h3>
      <p
        className={`mt-2 max-w-[300px] text-xs leading-relaxed ${
          isLight ? "text-slate-600" : "text-slate-300"
        }`}
      >
        You surged to <strong>{newXp} XP</strong> and unlocked your{" "}
        <strong>{toRank.name}</strong> avatar! Keep playing daily to grow all
        the way into a Hurricane.
      </p>

      <button
        type="button"
        onClick={onDismiss}
        className="mt-6 w-full max-w-[260px] rounded-full bg-gradient-to-r from-emerald-400 via-teal-400 to-cyan-400 py-3 text-sm font-extrabold text-slate-950 shadow-[0_8px_28px_rgba(16,185,129,0.38)] transition hover:brightness-105 active:scale-[0.98]"
      >
        Awesome! Continue
      </button>
    </div>
  );
}

