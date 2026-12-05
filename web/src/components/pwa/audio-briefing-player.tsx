"use client";

import { useCallback, useEffect, useMemo, useRef, useState } from "react";
import {
  ChevronDown,
  ChevronUp,
  Headphones,
  Pause,
  Play,
  SkipBack,
  SkipForward,
  X,
} from "lucide-react";

import { usePreferences } from "@/components/settings/preferences-provider";
import {
  buildAudioBriefingScript,
  splitIntoSubtitleLines,
  type AudioBriefingMode,
} from "@/lib/audio-briefing";
import type { DropWithMeta } from "@/types/database";

interface AudioBriefingPlayerProps {
  drops: DropWithMeta[];
  open: boolean;
  mode: AudioBriefingMode;
  singleDropId?: string;
  autoPlaySignal: number;
  onModeChange?: (mode: AudioBriefingMode) => void;
  onClose: () => void;
  onJumpToDrop?: (dropId: string) => void;
}

const SPEEDS = [1, 1.25, 1.5, 1.75];

function FramelessSineWaveform({
  isPlaying,
  isLight,
}: {
  isPlaying: boolean;
  isLight: boolean;
}) {
  const canvasRef = useRef<HTMLCanvasElement | null>(null);
  const amplitudeRef = useRef(0);
  const phaseRef = useRef(0);

  useEffect(() => {
    const canvas = canvasRef.current;
    if (!canvas) return;
    const ctx = canvas.getContext("2d");
    if (!ctx) return;

    let rafId = 0;

    const colors = isLight
      ? [
          { stroke: "rgba(79, 70, 229, 0.92)", width: 2.1, freq: 1.5, speed: 0.085, amp: 1.0 },
          { stroke: "rgba(37, 99, 235, 0.65)", width: 1.6, freq: 2.1, speed: 0.11, amp: 0.72 },
          { stroke: "rgba(14, 165, 233, 0.55)", width: 1.3, freq: 2.7, speed: 0.07, amp: 0.5 },
          { stroke: "rgba(139, 92, 246, 0.42)", width: 1.1, freq: 1.15, speed: 0.055, amp: 0.35 },
        ]
      : [
          { stroke: "rgba(56, 189, 248, 0.95)", width: 2.1, freq: 1.5, speed: 0.085, amp: 1.0 },
          { stroke: "rgba(129, 140, 248, 0.75)", width: 1.6, freq: 2.1, speed: 0.11, amp: 0.72 },
          { stroke: "rgba(167, 139, 250, 0.55)", width: 1.3, freq: 2.7, speed: 0.07, amp: 0.5 },
          { stroke: "rgba(34, 211, 238, 0.42)", width: 1.1, freq: 1.15, speed: 0.055, amp: 0.35 },
        ];

    const draw = () => {
      const dpr = Math.min(window.devicePixelRatio || 1, 2);
      const width = canvas.clientWidth || 320;
      const height = canvas.clientHeight || 40;

      if (canvas.width !== Math.round(width * dpr) || canvas.height !== Math.round(height * dpr)) {
        canvas.width = Math.round(width * dpr);
        canvas.height = Math.round(height * dpr);
      }

      ctx.setTransform(dpr, 0, 0, dpr, 0, 0);
      ctx.clearRect(0, 0, width, height);
      ctx.globalCompositeOperation = "source-over";

      const targetAmp = isPlaying ? 1 : 0;
      amplitudeRef.current += (targetAmp - amplitudeRef.current) * (isPlaying ? 0.14 : 0.22);
      if (!isPlaying && amplitudeRef.current < 0.01) {
        amplitudeRef.current = 0;
      }

      if (isPlaying) {
        phaseRef.current += 0.095;
      }

      const midY = height / 2;
      const maxWaveHeight = height * 0.42;

      colors.forEach((wave, waveIndex) => {
        ctx.beginPath();
        ctx.lineWidth = wave.width;
        ctx.strokeStyle = wave.stroke;
        ctx.lineCap = "round";

        for (let x = 0; x <= width; x += 2) {
          const normX = (x / width) * 2 - 1; // -1 to 1
          // Smooth bell attenuation at left & right edges (Siri iOS7 style)
          const attenuation = Math.pow(Math.max(0, 1 - normX * normX), 2.1);
          const angle =
            normX * Math.PI * wave.freq +
            phaseRef.current * (1 + waveIndex * 0.22) +
            waveIndex * 1.1;
          const y =
            midY +
            Math.sin(angle) * maxWaveHeight * wave.amp * amplitudeRef.current * attenuation;

          if (x === 0) {
            ctx.moveTo(x, y);
          } else {
            ctx.lineTo(x, y);
          }
        }
        ctx.stroke();
      });

      if (isPlaying || amplitudeRef.current > 0.005) {
        rafId = window.requestAnimationFrame(draw);
      }
    };

    draw();
    return () => {
      if (rafId) window.cancelAnimationFrame(rafId);
    };
  }, [isPlaying, isLight]);

  return (
    <div className="w-full px-6 py-1">
      <canvas
        ref={canvasRef}
        aria-hidden
        className="block h-10 w-full"
      />
    </div>
  );
}

function renderLiveLyricText(
  text: string,
  charIndex: number,
  isActive: boolean,
  isPlaying: boolean,
  isLight: boolean
) {
  if (!isActive || !isPlaying || charIndex <= 0) {
    return <span>{text}</span>;
  }

  const clamped = Math.min(text.length, charIndex);
  const nextSpace = text.indexOf(" ", clamped);
  const wordEnd = nextSpace === -1 ? text.length : nextSpace;

  const spoken = text.slice(0, clamped);
  const currentWord = text.slice(clamped, wordEnd);
  const remaining = text.slice(wordEnd);

  return (
    <>
      <span>{spoken}</span>
      <span
        className={`rounded px-0.5 ${
          isLight ? "bg-indigo-100 text-indigo-700" : "bg-cyan-400/25 text-cyan-200"
        }`}
      >
        {currentWord}
      </span>
      <span className="opacity-75">{remaining}</span>
    </>
  );
}

export function AudioBriefingPlayer({
  drops,
  open,
  mode,
  singleDropId,
  autoPlaySignal,
  onClose,
  onJumpToDrop,
}: AudioBriefingPlayerProps) {
  const { preferences } = usePreferences();
  const isLight = preferences.theme === "light";
  const isAmoled = preferences.theme === "amoled";

  const [anchorOverrides, setAnchorOverrides] = useState<Record<string, string>>({});
  const [isPlaying, setIsPlaying] = useState(false);
  const [activeLineIndex, setActiveLineIndex] = useState(0);
  const [charIndex, setCharIndex] = useState(0);
  const [minimized, setMinimized] = useState(false);
  const [speechSupported, setSpeechSupported] = useState(true);
  const [voices, setVoices] = useState<SpeechSynthesisVoice[]>([]);
  const [selectedVoiceUri, setSelectedVoiceUri] = useState<string>("");
  const [rateIndex, setRateIndex] = useState(() => {
    const idx = SPEEDS.indexOf(preferences.audioSpeed);
    return idx >= 0 ? idx : 0;
  });

  useEffect(() => {
    const idx = SPEEDS.indexOf(preferences.audioSpeed);
    if (idx >= 0) setRateIndex(idx);
  }, [preferences.audioSpeed]);

  const targetDrops = useMemo(() => {
    if (mode === "single") {
      const target = drops.find((d) => d.id === singleDropId) ?? drops[0];
      return target ? [target] : [];
    }
    return drops.slice(0, mode === "top5" ? 5 : 12);
  }, [drops, mode, singleDropId]);

  const targetKey = useMemo(
    () => `${mode}:${targetDrops.map((d) => d.id).join(",")}`,
    [mode, targetDrops]
  );

  const script = useMemo(
    () => buildAudioBriefingScript(drops, mode, singleDropId, anchorOverrides),
    [anchorOverrides, drops, mode, singleDropId]
  );

  const lines = useMemo(
    () => splitIntoSubtitleLines(script.segments),
    [script.segments]
  );

  const playbackRate = SPEEDS[rateIndex];
  const lineRefs = useRef<Array<HTMLButtonElement | null>>([]);
  const lyricsContainerRef = useRef<HTMLDivElement | null>(null);
  const intentionalStopRef = useRef(false);
  const fetchedKeysRef = useRef<Set<string>>(new Set());
  const linesRef = useRef(lines);
  linesRef.current = lines;

  // Fetch smooth TV News Anchor narration from agent-service via /api/audio-briefing
  useEffect(() => {
    if (!open || targetDrops.length === 0) return;
    if (fetchedKeysRef.current.has(targetKey)) return;
    fetchedKeysRef.current.add(targetKey);

    let cancelled = false;
    const loadAnchorScript = async () => {
      try {
        const response = await fetch("/api/audio-briefing", {
          method: "POST",
          headers: { "Content-Type": "application/json" },
          body: JSON.stringify({
            mode,
            stories: targetDrops.map((drop) => ({
              drop_id: drop.id,
              title: drop.title,
              source_label: drop.source.toUpperCase(),
              bullets: drop.summary_bullets,
            })),
          }),
        });
        if (!response.ok || cancelled) return;
        const data = (await response.json()) as {
          segments?: Record<string, string>;
        };
        if (data.segments && Object.keys(data.segments).length > 0 && !cancelled) {
          setAnchorOverrides((prev) => ({ ...prev, ...data.segments }));
        }
      } catch {
        // Fallback script already active seamlessly
      }
    };

    void loadAnchorScript();
    return () => {
      cancelled = true;
    };
  }, [mode, open, targetDrops, targetKey]);

  // Load natural English TTS voices
  useEffect(() => {
    if (typeof window === "undefined" || !("speechSynthesis" in window)) {
      setSpeechSupported(false);
      return;
    }

    const loadVoices = () => {
      const available = window.speechSynthesis
        .getVoices()
        .filter((v) => v.lang.toLowerCase().startsWith("en"));
      setVoices(available);
      if (!selectedVoiceUri && available.length > 0) {
        const preferred =
          available.find((v) =>
            /natural|google us english|samantha|aria|jenny|guy|andrew/i.test(v.name)
          ) || available[0];
        setSelectedVoiceUri(preferred.voiceURI);
      }
    };

    loadVoices();
    window.speechSynthesis.addEventListener?.("voiceschanged", loadVoices);
    return () => {
      window.speechSynthesis.removeEventListener?.("voiceschanged", loadVoices);
    };
  }, [selectedVoiceUri]);

  const stopSpeech = useCallback(() => {
    intentionalStopRef.current = true;
    if (typeof window !== "undefined" && "speechSynthesis" in window) {
      window.speechSynthesis.cancel();
    }
    setIsPlaying(false);
    setCharIndex(0);
  }, []);

  const resetToTopAndStop = useCallback(() => {
    stopSpeech();
    setActiveLineIndex(0);
    lyricsContainerRef.current?.scrollTo({ top: 0, behavior: "smooth" });
  }, [stopSpeech]);

  const speakFromLine = useCallback(
    (index: number, overrideRate?: number) => {
      const currentLines = linesRef.current;
      if (
        typeof window === "undefined" ||
        !("speechSynthesis" in window) ||
        currentLines.length === 0
      ) {
        return;
      }

      if (index < 0 || index >= currentLines.length) {
        resetToTopAndStop();
        return;
      }

      intentionalStopRef.current = true;
      window.speechSynthesis.cancel();

      const line = currentLines[index];
      setActiveLineIndex(index);
      setCharIndex(0);
      setIsPlaying(true);

      const prevLine = index > 0 ? currentLines[index - 1] : null;
      if (
        line.dropId &&
        onJumpToDrop &&
        (!prevLine || prevLine.dropId !== line.dropId)
      ) {
        onJumpToDrop(line.dropId);
      }

      const utterance = new SpeechSynthesisUtterance(line.text);
      utterance.rate = overrideRate ?? playbackRate;
      utterance.pitch = 1.0;

      const chosenVoice = voices.find((v) => v.voiceURI === selectedVoiceUri);
      if (chosenVoice) {
        utterance.voice = chosenVoice;
      }

      utterance.onboundary = (event) => {
        if (typeof event.charIndex === "number") {
          setCharIndex(event.charIndex);
        }
      };

      utterance.onend = () => {
        if (intentionalStopRef.current) return;
        const nextIndex = index + 1;
        if (nextIndex < linesRef.current.length) {
          speakFromLine(nextIndex, overrideRate ?? playbackRate);
        } else {
          // Completed all stories -> move back to top & stop cleanly
          resetToTopAndStop();
        }
      };

      utterance.onerror = () => {
        if (!intentionalStopRef.current) {
          setIsPlaying(false);
        }
      };

      intentionalStopRef.current = false;
      window.speechSynthesis.speak(utterance);
    },
    [onJumpToDrop, playbackRate, resetToTopAndStop, selectedVoiceUri, voices]
  );

  // Clean up speech synthesis on unmount
  useEffect(() => {
    return () => {
      if (typeof window !== "undefined" && "speechSynthesis" in window) {
        window.speechSynthesis.cancel();
      }
    };
  }, []);

  // Auto-play whenever user clicks Top News or story audio button
  const lastSignalRef = useRef(0);
  useEffect(() => {
    if (autoPlaySignal > 0 && autoPlaySignal !== lastSignalRef.current) {
      lastSignalRef.current = autoPlaySignal;
      setMinimized(false);
      setActiveLineIndex(0);
      if (linesRef.current.length > 0) {
        const timer = setTimeout(() => {
          speakFromLine(0);
        }, 140);
        return () => clearTimeout(timer);
      }
    }
  }, [autoPlaySignal, speakFromLine]);

  // Smoothly keep active lyric line centered (YouTube Music style)
  useEffect(() => {
    if (!minimized && open) {
      lineRefs.current[activeLineIndex]?.scrollIntoView({
        behavior: "smooth",
        block: "center",
      });
    }
  }, [activeLineIndex, minimized, open]);

  const handleTogglePlay = () => {
    if (isPlaying) {
      stopSpeech();
    } else {
      speakFromLine(activeLineIndex);
    }
  };

  const handleCycleSpeed = () => {
    const nextIdx = (rateIndex + 1) % SPEEDS.length;
    setRateIndex(nextIdx);
    if (isPlaying) {
      speakFromLine(activeLineIndex, SPEEDS[nextIdx]);
    }
  };

  const handleJumpPreviousStory = () => {
    const current = lines[activeLineIndex];
    if (!current) return;
    // If mid-story, go to start of current story; otherwise go to previous story
    const startOfCurrent = lines.findIndex(
      (l) => l.storyIndex === current.storyIndex
    );
    if (activeLineIndex > startOfCurrent) {
      speakFromLine(startOfCurrent);
      return;
    }
    const prevStoryIdx = Math.max(0, current.storyIndex - 1);
    const startOfPrev = lines.findIndex((l) => l.storyIndex === prevStoryIdx);
    speakFromLine(Math.max(0, startOfPrev));
  };

  const handleJumpNextStory = () => {
    const current = lines[activeLineIndex];
    if (!current) return;
    const nextStoryLine = lines.findIndex(
      (l) => l.storyIndex > current.storyIndex
    );
    if (nextStoryLine !== -1) {
      speakFromLine(nextStoryLine);
    } else {
      resetToTopAndStop();
    }
  };

  if (!open && !isPlaying) {
    return null;
  }

  const headerTitle = mode === "single" ? "Audio" : "Top News";
  const activeLine = lines[activeLineIndex] ?? lines[0];

  // Compact sleek mini-player nudge when minimized
  if (minimized) {
    return (
      <div
        className={`fixed bottom-[76px] left-1/2 z-40 w-[calc(100%-24px)] max-w-[416px] -translate-x-1/2 rounded-full border px-2.5 py-2 backdrop-blur-xl transition-colors ${
          isLight
            ? "border-slate-200/90 bg-white/95 shadow-[0_8px_24px_rgba(15,23,42,0.12)]"
            : isAmoled
            ? "border-white/12 bg-black/95 shadow-[0_8px_28px_rgba(0,0,0,0.85)]"
            : "border-white/12 bg-[#0F172A]/95 shadow-[0_8px_28px_rgba(2,6,23,0.7)]"
        }`}
      >
        <div className="flex items-center gap-2.5">
          <button
            type="button"
            onClick={handleTogglePlay}
            aria-label={isPlaying ? "Pause audio" : "Play audio"}
            className={`flex h-8 w-8 shrink-0 items-center justify-center rounded-full transition active:scale-95 ${
              isLight
                ? "bg-slate-900 text-white"
                : "bg-white text-slate-950"
            }`}
          >
            {isPlaying ? (
              <Pause className="h-3.5 w-3.5 fill-current" />
            ) : (
              <Play className="h-3.5 w-3.5 translate-x-0.5 fill-current" />
            )}
          </button>

          <button
            type="button"
            onClick={() => setMinimized(false)}
            className="min-w-0 flex-1 text-left"
          >
            <p
              className={`truncate text-xs font-bold leading-tight ${
                isLight ? "text-slate-900" : "text-white"
              }`}
            >
              {headerTitle}
            </p>
            <p
              className={`truncate text-[11px] leading-tight ${
                isLight ? "text-slate-500" : "text-slate-400"
              }`}
            >
              {activeLine?.text || "Listening..."}
            </p>
          </button>

          <button
            type="button"
            onClick={() => setMinimized(false)}
            aria-label="Expand player"
            className={`flex h-7 w-7 items-center justify-center rounded-full transition ${
              isLight
                ? "text-slate-500 hover:bg-slate-100 hover:text-slate-900"
                : "text-slate-400 hover:bg-white/10 hover:text-white"
            }`}
          >
            <ChevronUp className="h-4 w-4" />
          </button>
          <button
            type="button"
            onClick={() => {
              stopSpeech();
              onClose();
            }}
            aria-label="Close player"
            className={`flex h-7 w-7 items-center justify-center rounded-full transition ${
              isLight
                ? "text-slate-500 hover:bg-slate-100 hover:text-slate-900"
                : "text-slate-400 hover:bg-white/10 hover:text-white"
            }`}
          >
            <X className="h-4 w-4" />
          </button>
        </div>
      </div>
    );
  }

  return (
    <div
      onClick={() => setMinimized(true)}
      className={`fixed inset-0 z-50 flex items-end justify-center backdrop-blur-[2px] ${
        isLight ? "bg-slate-900/35" : "bg-black/65"
      }`}
    >
      <div
        onClick={(e) => e.stopPropagation()}
        className={`flex h-[68dvh] max-h-[540px] w-full max-w-[440px] flex-col rounded-t-[28px] border-t transition-colors ${
          isLight
            ? "border-slate-200 bg-white text-slate-900 shadow-[0_-12px_36px_rgba(15,23,42,0.16)]"
            : isAmoled
            ? "border-white/10 bg-black text-white shadow-[0_-12px_40px_rgba(0,0,0,0.9)]"
            : "border-white/10 bg-[#0B1120] text-white shadow-[0_-12px_40px_rgba(2,6,23,0.85)]"
        }`}
      >
        {/* Subtle drag handle */}
        <div className="flex justify-center pt-2.5">
          <span
            className={`h-1 w-9 rounded-full ${
              isLight ? "bg-slate-200" : "bg-white/15"
            }`}
          />
        </div>

        {/* Minimal Clean Header: Headphones + Top News / Audio + Minimize & Close */}
        <div className="flex items-center justify-between px-5 pb-2 pt-2.5">
          <div className="flex items-center gap-2">
            <Headphones
              className={`h-[18px] w-[18px] stroke-[2] ${
                isLight ? "text-slate-800" : "text-white"
              }`}
            />
            <h2 className="text-[15px] font-bold tracking-tight">
              {headerTitle}
            </h2>
          </div>

          <div className="flex items-center gap-1">
            <button
              type="button"
              onClick={() => setMinimized(true)}
              aria-label="Minimize audio player"
              className={`flex h-8 w-8 items-center justify-center rounded-full transition ${
                isLight
                  ? "text-slate-500 hover:bg-slate-100 hover:text-slate-900"
                  : "text-slate-400 hover:bg-white/[0.08] hover:text-white"
              }`}
            >
              <ChevronDown className="h-[18px] w-[18px]" />
            </button>
            <button
              type="button"
              onClick={() => {
                stopSpeech();
                onClose();
              }}
              aria-label="Close audio player"
              className={`flex h-8 w-8 items-center justify-center rounded-full transition ${
                isLight
                  ? "text-slate-500 hover:bg-slate-100 hover:text-slate-900"
                  : "text-slate-400 hover:bg-white/[0.08] hover:text-white"
              }`}
            >
              <X className="h-[18px] w-[18px]" />
            </button>
          </div>
        </div>

        {/* Frameless Layered Sine Waveform (stops flat when paused, zero box) */}
        <FramelessSineWaveform isPlaying={isPlaying} isLight={isLight} />

        {/* Merged YouTube Music-Style Auto-Scrolling Live Lyrics */}
        <div
          ref={lyricsContainerRef}
          className="dd-lyrics-mask flex-1 overflow-y-auto px-6 py-10 no-scrollbar"
        >
          {!speechSupported && (
            <p
              className={`mb-4 text-xs ${
                isLight ? "text-amber-700" : "text-amber-300"
              }`}
            >
              Audio playback is unavailable in this browser.
            </p>
          )}

          <div className="space-y-4 pb-20 pt-6">
            {lines.map((line, index) => {
              const isCurrent = index === activeLineIndex;
              return (
                <button
                  key={line.id}
                  ref={(el) => {
                    lineRefs.current[index] = el;
                  }}
                  type="button"
                  onClick={() => speakFromLine(index)}
                  className={`block w-full text-left transition-all duration-300 ${
                    isCurrent
                      ? `text-[16.5px] font-bold leading-[1.48] ${
                          isLight ? "text-slate-900" : "text-white"
                        }`
                      : `text-[14.5px] font-medium leading-[1.52] ${
                          isLight
                            ? "text-slate-900/30 hover:text-slate-900/65"
                            : "text-white/30 hover:text-white/65"
                        }`
                  }`}
                >
                  {renderLiveLyricText(
                    line.text,
                    charIndex,
                    isCurrent,
                    isPlaying,
                    isLight
                  )}
                </button>
              );
            })}
          </div>
        </div>

        {/* Compact Transport Bar (1x, Prev, 44px Play/Pause, Next) */}
        <div
          className={`flex items-center justify-between border-t px-5 pb-5 pt-3.5 ${
            isLight ? "border-slate-100" : "border-white/[0.07]"
          }`}
        >
          <button
            type="button"
            onClick={handleCycleSpeed}
            className={`w-12 rounded-full py-1 text-left text-xs font-bold tabular-nums transition ${
              isLight
                ? "text-slate-600 hover:text-slate-900"
                : "text-slate-300 hover:text-white"
            }`}
          >
            {playbackRate}x
          </button>

          <div className="flex items-center gap-5">
            <button
              type="button"
              onClick={handleJumpPreviousStory}
              aria-label="Previous story"
              className={`flex h-9 w-9 items-center justify-center rounded-full transition active:scale-95 ${
                isLight
                  ? "text-slate-700 hover:bg-slate-100"
                  : "text-slate-200 hover:bg-white/10"
              }`}
            >
              <SkipBack className="h-[19px] w-[19px] stroke-[1.9]" />
            </button>

            <button
              type="button"
              disabled={!speechSupported || lines.length === 0}
              onClick={handleTogglePlay}
              aria-label={isPlaying ? "Pause" : "Play"}
              className={`flex h-11 w-11 items-center justify-center rounded-full shadow-sm transition active:scale-95 disabled:opacity-40 ${
                isLight
                  ? "bg-slate-900 text-white hover:bg-slate-800"
                  : "bg-white text-slate-950 hover:bg-slate-200"
              }`}
            >
              {isPlaying ? (
                <Pause className="h-[18px] w-[18px] fill-current" />
              ) : (
                <Play className="h-[18px] w-[18px] translate-x-0.5 fill-current" />
              )}
            </button>

            <button
              type="button"
              onClick={handleJumpNextStory}
              aria-label="Next story"
              className={`flex h-9 w-9 items-center justify-center rounded-full transition active:scale-95 ${
                isLight
                  ? "text-slate-700 hover:bg-slate-100"
                  : "text-slate-200 hover:bg-white/10"
              }`}
            >
              <SkipForward className="h-[19px] w-[19px] stroke-[1.9]" />
            </button>
          </div>

          <div className="w-12" />
        </div>
      </div>
    </div>
  );
}
