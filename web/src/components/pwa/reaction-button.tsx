"use client";

import { useEffect, useRef, useState, type CSSProperties } from "react";

import { isNegativeReaction, REACTION_METADATA } from "@/lib/reactions";
import type { ReactionEmoji, ReactionSummary } from "@/types/database";

interface ReactionButtonProps {
  reaction: ReactionSummary;
  isLight: boolean;
  showLabel?: boolean;
  variant?: "pill" | "instagram" | "vertical";
  onToggle: (emoji: ReactionEmoji) => void;
}

interface SparkVector {
  tx: string;
  ty: string;
  size: string;
  delay: string;
}

const SPARK_VECTORS: SparkVector[] = [
  { tx: "-20px", ty: "-18px", size: "5px", delay: "0ms" },
  { tx: "0px", ty: "-24px", size: "4px", delay: "25ms" },
  { tx: "20px", ty: "-18px", size: "5px", delay: "10ms" },
  { tx: "-22px", ty: "6px", size: "4px", delay: "30ms" },
  { tx: "22px", ty: "6px", size: "4px", delay: "20ms" },
  { tx: "10px", ty: "-26px", size: "3.5px", delay: "40ms" },
];

function getSignalStyles(emoji: ReactionEmoji, isLight: boolean) {
  switch (emoji) {
    case "💡":
      return {
        active: isLight
          ? "border-amber-400 bg-amber-50 text-amber-800 shadow-[0_0_12px_rgba(245,158,11,0.22)]"
          : "border-amber-400/65 bg-amber-500/20 text-amber-200 shadow-[0_0_14px_rgba(251,191,36,0.28)]",
        ring: "border-amber-400",
        spark: "bg-amber-400",
        emojiAnim: "animate-dd-react-insightful",
      };
    case "⚡":
      return {
        active: isLight
          ? "border-sky-400 bg-sky-50 text-sky-700 shadow-[0_0_12px_rgba(14,165,233,0.2)]"
          : "border-sky-400/65 bg-sky-500/20 text-sky-200 shadow-[0_0_14px_rgba(56,189,248,0.28)]",
        ring: "border-sky-400",
        spark: "bg-sky-400",
        emojiAnim: "animate-dd-react-breaking",
      };
    case "👎":
      return {
        active: isLight
          ? "border-rose-300 bg-rose-50 text-rose-700"
          : "border-rose-400/50 bg-rose-500/20 text-rose-200",
        ring: "border-rose-400",
        spark: "bg-rose-400",
        emojiAnim: "animate-dd-react-negative",
      };
    case "👍":
    default:
      return {
        active: isLight
          ? "border-indigo-400 bg-indigo-50 text-indigo-700 shadow-[0_0_12px_rgba(99,102,241,0.2)]"
          : "border-cyan-400/60 bg-cyan-500/20 text-white shadow-[0_0_14px_rgba(34,211,238,0.26)]",
        ring: isLight ? "border-indigo-400" : "border-cyan-400",
        spark: isLight ? "bg-indigo-400" : "bg-cyan-400",
        emojiAnim: "animate-dd-react-useful",
      };
  }
}

function getCompactLabel(emoji: ReactionEmoji): string {
  switch (emoji) {
    case "👍":
      return "Useful";
    case "💡":
      return "Insight";
    case "⚡":
      return "Breaking";
    case "👎":
      return "Skip";
    default:
      return "";
  }
}

export function ReactionButton({
  reaction,
  isLight,
  showLabel = false,
  variant = "pill",
  onToggle,
}: ReactionButtonProps) {
  const [burstId, setBurstId] = useState(0);
  const [isBursting, setIsBursting] = useState(false);
  const timerRef = useRef<ReturnType<typeof setTimeout> | null>(null);

  const meta = REACTION_METADATA[reaction.emoji];
  const negative = isNegativeReaction(reaction.emoji);
  const style = getSignalStyles(reaction.emoji, isLight);

  useEffect(() => {
    return () => {
      if (timerRef.current) clearTimeout(timerRef.current);
    };
  }, []);

  const handleClick = () => {
    const willActivate = !reaction.reactedByMe;
    if (willActivate) {
      setBurstId((prev) => prev + 1);
      setIsBursting(true);
      if (timerRef.current) clearTimeout(timerRef.current);
      timerRef.current = setTimeout(() => setIsBursting(false), 660);
    }
    onToggle(reaction.emoji);
  };

  if (variant === "vertical") {
    return (
      <button
        type="button"
        title={meta?.tooltip ?? reaction.emoji}
        aria-label={meta?.tooltip ?? reaction.emoji}
        aria-pressed={reaction.reactedByMe}
        onClick={handleClick}
        className={`relative flex w-11 flex-col items-center justify-center gap-0.5 overflow-visible rounded-2xl border py-2 font-semibold tabular-nums transition-all duration-200 active:scale-90 ${
          reaction.reactedByMe
            ? style.active
            : isLight
            ? "border-slate-200/80 bg-slate-50/90 text-slate-700 hover:bg-slate-100"
            : "border-white/10 bg-white/[0.05] text-slate-200 hover:bg-white/[0.1]"
        }`}
      >
        {isBursting && !negative && (
          <span
            key={burstId}
            aria-hidden
            className="pointer-events-none absolute inset-0 overflow-visible"
          >
            <span
              className={`animate-dd-react-ring absolute inset-0 rounded-2xl border-2 ${style.ring}`}
            />
            {SPARK_VECTORS.map((spark, index) => (
              <span
                key={index}
                className={`animate-dd-react-spark absolute left-1/2 top-1/2 rounded-full ${style.spark}`}
                style={
                  {
                    width: spark.size,
                    height: spark.size,
                    animationDelay: spark.delay,
                    "--tx": spark.tx,
                    "--ty": spark.ty,
                  } as CSSProperties
                }
              />
            ))}
            <span className="animate-dd-react-float absolute left-1/2 top-0 text-lg leading-none">
              {reaction.emoji}
            </span>
          </span>
        )}

        <span
          key={isBursting ? `emoji-${burstId}` : "emoji-idle"}
          className={`inline-block text-[20px] leading-none ${
            isBursting ? style.emojiAnim : ""
          }`}
        >
          {reaction.emoji}
        </span>

        {meta?.showPublicCount && reaction.count > 0 && (
          <span
            key={`count-${reaction.count}`}
            className="animate-dd-react-count text-[11px] font-bold leading-none"
          >
            {reaction.count}
          </span>
        )}
      </button>
    );
  }

  if (variant === "instagram") {
    return (
      <button
        type="button"
        title={meta?.tooltip ?? reaction.emoji}
        aria-label={meta?.tooltip ?? reaction.emoji}
        aria-pressed={reaction.reactedByMe}
        onClick={handleClick}
        className={`relative flex flex-1 flex-col items-center justify-center gap-1 overflow-visible rounded-xl border py-1.5 font-semibold tabular-nums transition-all duration-200 active:scale-90 ${
          reaction.reactedByMe
            ? style.active
            : isLight
            ? "border-transparent bg-transparent text-slate-700 hover:bg-slate-100/80"
            : "border-transparent bg-transparent text-slate-200 hover:bg-white/[0.06]"
        }`}
      >
        {isBursting && !negative && (
          <span
            key={burstId}
            aria-hidden
            className="pointer-events-none absolute inset-0 overflow-visible"
          >
            <span
              className={`animate-dd-react-ring absolute inset-0 rounded-xl border-2 ${style.ring}`}
            />
            {SPARK_VECTORS.map((spark, index) => (
              <span
                key={index}
                className={`animate-dd-react-spark absolute left-1/2 top-1/2 rounded-full ${style.spark}`}
                style={
                  {
                    width: spark.size,
                    height: spark.size,
                    animationDelay: spark.delay,
                    "--tx": spark.tx,
                    "--ty": spark.ty,
                  } as CSSProperties
                }
              />
            ))}
            <span className="animate-dd-react-float absolute left-1/2 top-0 text-xl leading-none">
              {reaction.emoji}
            </span>
          </span>
        )}

        <div className="flex items-center justify-center gap-1.5">
          <span
            key={isBursting ? `emoji-${burstId}` : "emoji-idle"}
            className={`inline-block text-[22px] leading-none ${
              isBursting ? style.emojiAnim : ""
            }`}
          >
            {reaction.emoji}
          </span>
          {meta?.showPublicCount && reaction.count > 0 && (
            <span
              key={`count-${reaction.count}`}
              className="animate-dd-react-count text-[13px] font-bold leading-none"
            >
              {reaction.count}
            </span>
          )}
        </div>

        <span
          className={`text-[10px] font-medium leading-none tracking-tight ${
            reaction.reactedByMe
              ? "font-semibold opacity-100"
              : isLight
              ? "text-slate-400"
              : "text-slate-500"
          }`}
        >
          {getCompactLabel(reaction.emoji)}
        </span>
      </button>
    );
  }

  return (
    <button
      type="button"
      title={meta?.tooltip ?? reaction.emoji}
      aria-label={meta?.tooltip ?? reaction.emoji}
      aria-pressed={reaction.reactedByMe}
      onClick={handleClick}
      className={`relative inline-flex items-center overflow-visible rounded-full border font-semibold tabular-nums transition-all duration-200 active:scale-90 ${
        showLabel ? "gap-1.5 px-2.5 py-1 text-xs" : "gap-1 px-2 py-1 text-xs"
      } ${
        reaction.reactedByMe
          ? style.active
          : isLight
          ? "border-slate-200 bg-slate-50 text-slate-700 hover:border-slate-300"
          : "border-white/10 bg-white/[0.04] text-slate-200 hover:border-white/25"
      }`}
    >
      {/* Positive celebration burst: expanding ring + radial sparks + floating ghost emoji */}
      {isBursting && !negative && (
        <span
          key={burstId}
          aria-hidden
          className="pointer-events-none absolute inset-0 overflow-visible"
        >
          <span
            className={`animate-dd-react-ring absolute inset-0 rounded-full border-2 ${style.ring}`}
          />
          {SPARK_VECTORS.map((spark, index) => (
            <span
              key={index}
              className={`animate-dd-react-spark absolute left-1/2 top-1/2 rounded-full ${style.spark}`}
              style={
                {
                  width: spark.size,
                  height: spark.size,
                  animationDelay: spark.delay,
                  "--tx": spark.tx,
                  "--ty": spark.ty,
                } as CSSProperties
              }
            />
          ))}
          <span className="animate-dd-react-float absolute left-1/2 top-0 text-sm leading-none">
            {reaction.emoji}
          </span>
        </span>
      )}

      <span
        key={isBursting ? `emoji-${burstId}` : "emoji-idle"}
        className={`inline-block leading-none ${
          isBursting ? style.emojiAnim : ""
        }`}
      >
        {reaction.emoji}
      </span>

      {showLabel && <span>{meta?.label ?? reaction.emoji}</span>}

      {meta?.showPublicCount && reaction.count > 0 && (
        <span
          key={`count-${reaction.count}`}
          className={`animate-dd-react-count leading-none ${
            showLabel ? "font-mono text-[11px] opacity-80" : "text-[11px]"
          }`}
        >
          {reaction.count}
        </span>
      )}
    </button>
  );
}
