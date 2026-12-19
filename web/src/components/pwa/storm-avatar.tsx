"use client";

import { useEffect, useState } from "react";
import { Lock, Sparkles, X } from "lucide-react";

import { DROP_RANK_TIERS, type DropRankTier } from "@/lib/game-ranks";

export type StormRankId = DropRankTier["id"];

interface EyeBox {
  cx: number; // % of inner avatar width
  cy: number; // % of inner avatar height
  w: number; // % width
  h: number; // % height
}

interface RankVisualConfig {
  ring: string;
  glow: string;
  badgeBg: string;
  lidTop: string;
  lidBottom: string;
  lashColor: string;
  tagline: string;
  eyes: [EyeBox, EyeBox];
}

const RANK_VISUALS: Record<StormRankId, RankVisualConfig> = {
  dewdrop: {
    ring: "conic-gradient(from 0deg, #38bdf8, #67e8f9, #bae6fd, #0284c7, #38bdf8)",
    glow: "0 0 24px rgba(56, 189, 248, 0.52)",
    badgeBg: "from-sky-400 to-cyan-400",
    lidTop: "#63CEF8",
    lidBottom: "#3EB5E8",
    lashColor: "#144D6D",
    tagline: "Curious first drop — every legendary storm begins right here!",
    eyes: [
      { cx: 41.0, cy: 51.2, w: 10.6, h: 10.8 },
      { cx: 59.0, cy: 51.2, w: 10.6, h: 10.8 },
    ],
  },
  rainmaker: {
    ring: "conic-gradient(from 0deg, #22d3ee, #3b82f6, #7dd3fc, #06b6d4, #22d3ee)",
    glow: "0 0 26px rgba(34, 211, 238, 0.58)",
    badgeBg: "from-cyan-400 to-blue-500",
    lidTop: "#BDE6F8",
    lidBottom: "#8CCCEA",
    lashColor: "#1F4260",
    tagline: "Joyful cloud bringer — turning daily habits into steady momentum.",
    eyes: [
      { cx: 38.6, cy: 44.2, w: 12.6, h: 11.6 },
      { cx: 61.2, cy: 44.2, w: 12.6, h: 11.6 },
    ],
  },
  hailstorm: {
    ring: "conic-gradient(from 0deg, #818cf8, #38bdf8, #e0f2fe, #6366f1, #818cf8)",
    glow: "0 0 28px rgba(129, 140, 248, 0.62)",
    badgeBg: "from-indigo-400 to-sky-400",
    lidTop: "#8FD8F8",
    lidBottom: "#5CB5E3",
    lashColor: "#144266",
    tagline: "Crystalline focus — sharp reflexes that freeze fake news cold.",
    eyes: [
      { cx: 38.5, cy: 43.0, w: 13.6, h: 10.8 },
      { cx: 61.5, cy: 43.0, w: 13.6, h: 10.8 },
    ],
  },
  cloudburst: {
    ring: "conic-gradient(from 0deg, #a855f7, #facc15, #38bdf8, #7c3aed, #a855f7)",
    glow: "0 0 30px rgba(168, 85, 247, 0.65)",
    badgeBg: "from-violet-500 to-amber-400",
    lidTop: "#8286CA",
    lidBottom: "#5E62A6",
    lashColor: "#242550",
    tagline: "Electric thunder-spirit — crackling with unstoppable daily streaks!",
    eyes: [
      { cx: 41.5, cy: 42.2, w: 11.2, h: 10.8 },
      { cx: 58.5, cy: 42.2, w: 11.2, h: 10.8 },
    ],
  },
  hurricane: {
    ring: "conic-gradient(from 0deg, #ec4899, #a855f7, #f59e0b, #22d3ee, #ec4899)",
    glow: "0 0 34px rgba(236, 72, 153, 0.68)",
    badgeBg: "from-fuchsia-500 via-violet-500 to-amber-400",
    lidTop: "#8C78CA",
    lidBottom: "#6953AA",
    lashColor: "#2A1A52",
    tagline: "Apex cosmic cyclone — the ultimate master of Daily Drop!",
    eyes: [
      { cx: 41.8, cy: 46.8, w: 11.2, h: 9.0 },
      { cx: 57.6, cy: 46.0, w: 11.2, h: 9.0 },
    ],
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
  blink?: boolean;
  showAura?: boolean;
  className?: string;
}

export function StormAvatar({
  rankId,
  size = 76,
  animate = true,
  blink = true,
  showAura = true,
  className = "",
}: StormAvatarProps) {
  const visual = RANK_VISUALS[rankId] ?? RANK_VISUALS.dewdrop;
  const ringPad = Math.max(3, Math.round(size * 0.055));
  const [tapBlink, setTapBlink] = useState(false);

  const shouldBlink = blink && size >= 44;

  const triggerManualBlink = () => {
    if (!shouldBlink) return;
    setTapBlink(true);
    window.setTimeout(() => setTapBlink(false), 210);
  };

  return (
    <div
      onClick={shouldBlink ? triggerManualBlink : undefined}
      className={`relative inline-flex shrink-0 items-center justify-center rounded-full select-none transition-transform duration-150 ${
        animate ? "animate-dd-avatar-float" : ""
      } ${shouldBlink ? "cursor-pointer active:scale-95" : ""} ${className}`}
      style={{
        width: size,
        height: size,
        boxShadow: showAura ? visual.glow : undefined,
      }}
    >
      {showAura && (
        <span
          aria-hidden
          className="animate-dd-aura-spin pointer-events-none absolute inset-0 rounded-full opacity-95"
          style={{
            background: visual.ring,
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

        {/* Calibrated living eyelids over both eyes for natural Pixar blinking */}
        {shouldBlink &&
          visual.eyes.map((eye, idx) => (
            <div
              key={`${rankId}-eye-${idx}`}
              aria-hidden
              className="pointer-events-none absolute overflow-hidden rounded-full"
              style={{
                left: `${eye.cx - eye.w / 2}%`,
                top: `${eye.cy - eye.h / 2}%`,
                width: `${eye.w}%`,
                height: `${eye.h}%`,
              }}
            >
              {/* Upper eyelid */}
              <div
                className={tapBlink ? "" : "animate-dd-blink-top"}
                style={{
                  position: "absolute",
                  inset: 0,
                  transformOrigin: "top center",
                  transform: tapBlink ? "scaleY(1)" : undefined,
                  transition: tapBlink ? "transform 95ms ease-in-out" : undefined,
                  background: `linear-gradient(180deg, ${visual.lidTop} 0%, ${visual.lidBottom} 82%, ${visual.lashColor} 100%)`,
                  borderBottomLeftRadius: "50%",
                  borderBottomRightRadius: "50%",
                }}
              />
              {/* Lower eyelid */}
              <div
                className={tapBlink ? "" : "animate-dd-blink-bottom"}
                style={{
                  position: "absolute",
                  inset: 0,
                  transformOrigin: "bottom center",
                  transform: tapBlink ? "scaleY(0.35)" : undefined,
                  transition: tapBlink ? "transform 95ms ease-in-out" : undefined,
                  background: `linear-gradient(0deg, ${visual.lidBottom} 0%, ${visual.lidTop} 100%)`,
                }}
              />
            </div>
          ))}

        <span
          aria-hidden
          className="pointer-events-none absolute inset-0 rounded-full ring-1 ring-inset ring-white/30"
        />
      </div>
    </div>
  );
}

interface StormAvatarPreviewModalProps {
  selectedRank: DropRankTier;
  playerXp: number;
  isLight: boolean;
  isAmoled: boolean;
  onSelectRank: (tier: DropRankTier) => void;
  onClose: () => void;
}

/**
 * Interactive Storm Rank Avatar Showcase modal opened when tapping
 * Dewdrop / Rainmaker / Hailstorm / Cloudburst / Hurricane on the rank track.
 */
export function StormAvatarPreviewModal({
  selectedRank,
  playerXp,
  isLight,
  isAmoled,
  onSelectRank,
  onClose,
}: StormAvatarPreviewModalProps) {
  const visual = RANK_VISUALS[selectedRank.id] ?? RANK_VISUALS.dewdrop;
  const isUnlocked = playerXp >= selectedRank.minXp;
  const xpNeeded = Math.max(0, selectedRank.minXp - playerXp);

  return (
    <div
      onClick={onClose}
      className="pointer-events-auto absolute inset-0 z-50 flex items-center justify-center bg-black/60 p-5 backdrop-blur-md"
    >
      <div
        onClick={(e) => e.stopPropagation()}
        className={`animate-dd-evolve-burst relative w-full max-w-[330px] rounded-[28px] border p-5 text-center shadow-2xl ${
          isLight
            ? "border-sky-200 bg-white text-slate-900"
            : isAmoled
            ? "border-white/15 bg-[#090B10] text-white"
            : "border-sky-400/30 bg-[#0D1C38] text-white"
        }`}
      >
        <button
          type="button"
          onClick={onClose}
          aria-label="Close avatar preview"
          className={`absolute right-3.5 top-3.5 flex h-8 w-8 items-center justify-center rounded-full transition ${
            isLight
              ? "bg-slate-100 text-slate-600 hover:bg-slate-200"
              : "bg-white/10 text-slate-300 hover:bg-white/20"
          }`}
        >
          <X className="h-4 w-4" />
        </button>

        {/* Living blinking mascot avatar */}
        <div className="mt-1 flex flex-col items-center">
          <StormAvatar
            key={selectedRank.id}
            rankId={selectedRank.id}
            size={132}
            animate
            blink
            showAura
          />

          <span
            className={`mt-3.5 inline-flex items-center gap-1 rounded-full px-3 py-0.5 text-[10.5px] font-black uppercase tracking-wider ${
              isUnlocked
                ? `bg-gradient-to-r text-slate-950 ${visual.badgeBg}`
                : isLight
                ? "bg-slate-100 text-slate-600"
                : "bg-white/10 text-slate-300"
            }`}
          >
            {isUnlocked ? (
              <>
                <Sparkles className="h-3 w-3" />
                Unlocked · {selectedRank.minXp} XP
              </>
            ) : (
              <>
                <Lock className="h-3 w-3" />
                {xpNeeded} XP more to unlock
              </>
            )}
          </span>

          <h3 className="mt-2 text-xl font-black tracking-tight">
            {selectedRank.emoji} {selectedRank.name}
          </h3>
          <p
            className={`mt-1 text-xs leading-relaxed ${
              isLight ? "text-slate-600" : "text-slate-300"
            }`}
          >
            {visual.tagline}
          </p>
        </div>

        {/* Quick switcher across all 5 Storm Ranks */}
        <div className="mt-4 grid grid-cols-5 gap-1.5">
          {DROP_RANK_TIERS.map((tier) => {
            const active = tier.id === selectedRank.id;
            return (
              <button
                key={tier.id}
                type="button"
                onClick={() => onSelectRank(tier)}
                className={`flex flex-col items-center rounded-xl border py-1.5 transition active:scale-95 ${
                  active
                    ? isLight
                      ? "border-sky-400 bg-sky-50"
                      : "border-cyan-400/60 bg-cyan-500/20"
                    : isLight
                    ? "border-slate-200 bg-slate-50/70 hover:bg-slate-100"
                    : "border-white/10 bg-white/[0.04] hover:bg-white/10"
                }`}
              >
                <StormAvatar
                  rankId={tier.id}
                  size={28}
                  animate={false}
                  blink={false}
                  showAura={active}
                />
                <span className="mt-1 truncate text-[8.5px] font-bold">
                  {tier.name}
                </span>
              </button>
            );
          })}
        </div>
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
    RANK_VISUALS[toRank.id]?.badgeBg ?? "from-sky-400 to-cyan-400";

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
          className={
            revealed ? "animate-dd-evolve-burst" : "scale-95 opacity-80 transition"
          }
        >
          <StormAvatar
            rankId={revealed ? toRank.id : fromRank.id}
            size={136}
            animate={revealed}
            blink={revealed}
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
