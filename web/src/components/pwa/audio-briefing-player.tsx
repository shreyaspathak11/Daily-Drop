"use client";

import { useCallback, useEffect, useMemo, useRef, useState } from "react";
import {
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

interface LyricLine {
  text: string;
  charStart: number;
  charEnd: number;
}

const SPEEDS = [1, 1.25, 1.5, 1.75];
const SENTENCE_RE = /[^.!?]+(?:[.!?]+|$)/g;

/**
 * Splits ONE unified broadcast script into synced YouTube Music-style lyric lines
 * with exact character offsets — spoken voice and visible text come from the exact same string.
 */
function buildLyricLines(scriptText: string): LyricLine[] {
  const lines: LyricLine[] = [];
  if (!scriptText.trim()) return lines;

  SENTENCE_RE.lastIndex = 0;
  let match: RegExpExecArray | null;
  while ((match = SENTENCE_RE.exec(scriptText)) !== null) {
    const full = match[0];
    const trimmed = full.trim();
    if (!trimmed) continue;
    const leadingSpaces = full.indexOf(trimmed);
    const start = match.index + (leadingSpaces > 0 ? leadingSpaces : 0);
    lines.push({
      text: trimmed,
      charStart: start,
      charEnd: start + trimmed.length,
    });
  }

  return lines;
}

function findActiveLineIndex(lines: LyricLine[], wordStart: number): number {
  if (lines.length === 0) return -1;
  for (let i = 0; i < lines.length; i += 1) {
    const line = lines[i];
    if (wordStart >= line.charStart && wordStart < line.charEnd) {
      return i;
    }
  }
  if (wordStart > 0) {
    return lines.length - 1;
  }
  return 0;
}

/**
 * Classic iOS 7 SiriWaveform canvas — exact match for Flutter SiriWaveform.ios7
 * (frequency 6, 5 layered curves, accent color while speaking, crisp flat center line when paused).
 */
function IOS7SiriWaveform({
  isPlaying,
  isLight,
}: {
  isPlaying: boolean;
  isLight: boolean;
}) {
  const canvasRef = useRef<HTMLCanvasElement | null>(null);
  const ampRef = useRef(0);
  const phaseRef = useRef(0);

  useEffect(() => {
    const canvas = canvasRef.current;
    if (!canvas) return;
    const ctx = canvas.getContext("2d");
    if (!ctx) return;

    let rafId = 0;
    const accentRgb = isLight ? "37, 99, 235" : "56, 189, 248";
    const mutedRgb = isLight ? "148, 163, 184" : "100, 116, 139";

    const curves = [
      { attenuation: -2, width: 1.0, opacity: 0.14 },
      { attenuation: -6, width: 1.0, opacity: 0.22 },
      { attenuation: 4, width: 1.15, opacity: 0.38 },
      { attenuation: 2, width: 1.35, opacity: 0.62 },
      { attenuation: 1, width: 1.85, opacity: 1.0 },
    ];

    const K = 4;
    const frequency = 6;

    const draw = () => {
      const dpr = Math.min(window.devicePixelRatio || 1, 2);
      const width = canvas.clientWidth || 340;
      const height = canvas.clientHeight || 38;

      if (
        canvas.width !== Math.round(width * dpr) ||
        canvas.height !== Math.round(height * dpr)
      ) {
        canvas.width = Math.round(width * dpr);
        canvas.height = Math.round(height * dpr);
      }

      ctx.setTransform(dpr, 0, 0, dpr, 0, 0);
      ctx.clearRect(0, 0, width, height);
      ctx.globalCompositeOperation = "source-over";

      const targetAmp = isPlaying ? 0.85 : 0;
      ampRef.current += (targetAmp - ampRef.current) * (isPlaying ? 0.16 : 0.28);
      if (!isPlaying && ampRef.current < 0.008) {
        ampRef.current = 0;
      }

      if (isPlaying) {
        phaseRef.current = (phaseRef.current + Math.PI * 0.16) % (Math.PI * 200);
      }

      const midY = height / 2;
      const maxY = height * 0.44;
      const rgb = isPlaying ? accentRgb : mutedRgb;

      if (ampRef.current === 0) {
        ctx.beginPath();
        ctx.lineWidth = 1.5;
        ctx.strokeStyle = `rgba(${rgb}, 0.45)`;
        ctx.moveTo(0, midY);
        ctx.lineTo(width, midY);
        ctx.stroke();
      } else {
        for (const curve of curves) {
          ctx.beginPath();
          ctx.lineWidth = curve.width;
          ctx.strokeStyle = `rgba(${rgb}, ${curve.opacity})`;

          for (let px = 0; px <= width; px += 2) {
            const x = (px / width) * 4 - 2;
            const globAtt = Math.pow(K / (K + Math.pow(x, 4)), K);
            const y =
              midY +
              globAtt *
                ((maxY * ampRef.current) / curve.attenuation) *
                Math.sin(frequency * x - phaseRef.current);

            if (px === 0) ctx.moveTo(px, y);
            else ctx.lineTo(px, y);
          }
          ctx.stroke();
        }
      }

      if (isPlaying || ampRef.current > 0) {
        rafId = window.requestAnimationFrame(draw);
      }
    };

    draw();
    return () => {
      if (rafId) window.cancelAnimationFrame(rafId);
    };
  }, [isPlaying, isLight]);

  return (
    <div className="w-full px-5">
      <canvas ref={canvasRef} aria-hidden className="block h-[38px] w-full" />
    </div>
  );
}

function LyricLineText({
  text,
  highlightWord,
  wordStart,
  wordEnd,
  isLight,
}: {
  text: string;
  highlightWord: boolean;
  wordStart: number;
  wordEnd: number;
  isLight: boolean;
}) {
  if (
    !highlightWord ||
    wordEnd <= wordStart ||
    wordStart < 0 ||
    wordEnd > text.length
  ) {
    return <span>{text}</span>;
  }

  return (
    <>
      <span>{text.slice(0, wordStart)}</span>
      <span className={isLight ? "text-blue-600" : "text-sky-400"}>
        {text.slice(wordStart, wordEnd)}
      </span>
      <span>{text.slice(wordEnd)}</span>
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
}: AudioBriefingPlayerProps) {
  const { preferences, updatePreferences } = usePreferences();
  const isLight = preferences.theme === "light";
  const isAmoled = preferences.theme === "amoled";
  const isSingle = mode === "single";

  const [scriptText, setScriptText] = useState<string>("");
  const [miniTitle, setMiniTitle] = useState<string>("Top News");
  const [isLoadingScript, setIsLoadingScript] = useState(false);
  const [isPlaying, setIsPlaying] = useState(false);
  const [wordStart, setWordStart] = useState(0);
  const [wordEnd, setWordEnd] = useState(0);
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

  const lyricLines = useMemo(() => buildLyricLines(scriptText), [scriptText]);
  const activeLineIdx = useMemo(
    () => findActiveLineIndex(lyricLines, wordStart),
    [lyricLines, wordStart]
  );

  const playbackRate = SPEEDS[rateIndex];
  const playbackRateRef = useRef(playbackRate);
  playbackRateRef.current = playbackRate;
  const scriptTextRef = useRef(scriptText);
  scriptTextRef.current = scriptText;

  const lineRefs = useRef<Array<HTMLButtonElement | null>>([]);
  const lyricsScrollRef = useRef<HTMLDivElement | null>(null);
  const loadGenRef = useRef(0);
  const speechSessionIdRef = useRef(0);
  const fallbackTimerRef = useRef<number | null>(null);
  const startDelayTimerRef = useRef<number | null>(null);
  const boundaryFiredRef = useRef(false);

  const clearTimers = useCallback(() => {
    if (fallbackTimerRef.current !== null) {
      window.clearInterval(fallbackTimerRef.current);
      fallbackTimerRef.current = null;
    }
    if (startDelayTimerRef.current !== null) {
      window.clearTimeout(startDelayTimerRef.current);
      startDelayTimerRef.current = null;
    }
  }, []);

  // Load best natural English TTS voice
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
            /natural|aria|jenny|andrew|guy|google us english|samantha/i.test(
              v.name
            )
          ) ||
          available.find((v) => v.lang === "en-US") ||
          available[0];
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
    speechSessionIdRef.current += 1;
    clearTimers();
    if (typeof window !== "undefined" && "speechSynthesis" in window) {
      window.speechSynthesis.cancel();
    }
    setIsPlaying(false);
  }, [clearTimers]);

  const resetToTopAndStop = useCallback(() => {
    stopSpeech();
    setWordStart(0);
    setWordEnd(0);
    lyricsScrollRef.current?.scrollTo({ top: 0, behavior: "smooth" });
  }, [stopSpeech]);

  /**
   * Speaks the exact unified [textOverride ?? scriptTextRef.current] from [charOffset]
   * with a per-utterance session ID so speed changes, pauses, and jumps never race.
   */
  const speakFromOffset = useCallback(
    (options?: { charOffset?: number; rate?: number; textOverride?: string }) => {
      const fullText = (options?.textOverride ?? scriptTextRef.current).trim();
      if (
        typeof window === "undefined" ||
        !("speechSynthesis" in window) ||
        !fullText
      ) {
        return;
      }

      const sessionId = ++speechSessionIdRef.current;
      clearTimers();

      const synth = window.speechSynthesis;
      const wasActive = synth.speaking || synth.pending;
      synth.cancel();

      const safeOffset = Math.max(
        0,
        Math.min(fullText.length - 1, options?.charOffset ?? 0)
      );
      const spokenSlice = fullText.slice(safeOffset).trimStart();
      const actualOffset = fullText.length - spokenSlice.length;
      const rate = options?.rate ?? playbackRateRef.current;

      setWordStart(actualOffset);
      setWordEnd(actualOffset);
      setIsPlaying(true);

      const launchUtterance = () => {
        if (sessionId !== speechSessionIdRef.current) return;

        const utterance = new SpeechSynthesisUtterance(spokenSlice);
        utterance.rate = rate;
        utterance.pitch = 1.02;

        const chosenVoice = voices.find((v) => v.voiceURI === selectedVoiceUri);
        if (chosenVoice) {
          utterance.voice = chosenVoice;
        }

        boundaryFiredRef.current = false;
        const startedAt = Date.now();

        utterance.onboundary = (event) => {
          if (sessionId !== speechSessionIdRef.current) return;
          if (typeof event.charIndex === "number") {
            boundaryFiredRef.current = true;
            if (fallbackTimerRef.current !== null) {
              window.clearInterval(fallbackTimerRef.current);
              fallbackTimerRef.current = null;
            }
            const globalStart = Math.min(
              fullText.length,
              actualOffset + event.charIndex
            );
            const nextSpace = fullText.indexOf(" ", globalStart);
            const globalEnd =
              event.charLength && event.charLength > 0
                ? Math.min(fullText.length, globalStart + event.charLength)
                : nextSpace === -1
                ? fullText.length
                : nextSpace;
            setWordStart(globalStart);
            setWordEnd(globalEnd);
          }
        };

        // Smooth fallback tracker when a browser voice does not emit onboundary events
        fallbackTimerRef.current = window.setInterval(() => {
          if (
            sessionId !== speechSessionIdRef.current ||
            boundaryFiredRef.current
          ) {
            if (fallbackTimerRef.current !== null) {
              window.clearInterval(fallbackTimerRef.current);
              fallbackTimerRef.current = null;
            }
            return;
          }
          const elapsedSec = (Date.now() - startedAt) / 1000;
          const approxLocal = Math.min(
            spokenSlice.length - 1,
            Math.floor(elapsedSec * 15.2 * rate)
          );
          if (approxLocal > 0) {
            const globalApprox = actualOffset + approxLocal;
            const wordBoundary = fullText.lastIndexOf(" ", globalApprox);
            const start =
              wordBoundary < actualOffset ? actualOffset : wordBoundary + 1;
            const nextSpace = fullText.indexOf(" ", start);
            const end = nextSpace === -1 ? fullText.length : nextSpace;
            setWordStart(start);
            setWordEnd(end);
          }
        }, 200);

        utterance.onend = () => {
          if (sessionId !== speechSessionIdRef.current) return;
          clearTimers();
          resetToTopAndStop();
        };

        utterance.onerror = () => {
          if (sessionId !== speechSessionIdRef.current) return;
          clearTimers();
          setIsPlaying(false);
        };

        synth.speak(utterance);
      };

      if (wasActive) {
        startDelayTimerRef.current = window.setTimeout(launchUtterance, 65);
      } else {
        launchUtterance();
      }
    },
    [clearTimers, resetToTopAndStop, selectedVoiceUri, voices]
  );

  // Load the exact briefing script:
  // - Top News -> directly from backend pre-generated Top 5 AI briefing (/api/audio-briefing)
  // - Single Story -> exact headline + paragraph of the selected Short
  const loadAndSpeak = useCallback(async () => {
    const gen = ++loadGenRef.current;

    if (mode === "single") {
      const target =
        drops.find((d) => d.id === singleDropId) ?? drops[0] ?? null;
      const singleScript = buildAudioBriefingScript(drops, "single", singleDropId);
      const exactText = singleScript.segments
        .map((s) => s.spokenText)
        .join(" ")
        .trim();

      setMiniTitle(target?.title || "Audio");
      setScriptText(exactText);
      scriptTextRef.current = exactText;
      setIsLoadingScript(false);
      if (exactText) {
        speakFromOffset({ charOffset: 0, textOverride: exactText });
      }
      return;
    }

    setMiniTitle("Top News");
    setIsLoadingScript(true);
    setScriptText("");
    scriptTextRef.current = "";

    let backendScript = "";
    try {
      const response = await fetch("/api/audio-briefing?mode=top5", {
        cache: "no-store",
      });
      if (response.ok) {
        const data = (await response.json()) as { scriptText?: string };
        backendScript = (data.scriptText || "").trim();
      }
    } catch {
      // Handled by fallback below
    }

    if (gen !== loadGenRef.current) return;

    if (!backendScript) {
      const fallback = buildAudioBriefingScript(drops, "top5");
      backendScript = fallback.segments
        .map((s) => s.spokenText)
        .join(" ")
        .trim();
    }

    setScriptText(backendScript);
    scriptTextRef.current = backendScript;
    setIsLoadingScript(false);

    if (backendScript) {
      speakFromOffset({ charOffset: 0, textOverride: backendScript });
    }
  }, [drops, mode, singleDropId, speakFromOffset]);

  // Clean up on unmount
  useEffect(() => {
    return () => {
      speechSessionIdRef.current += 1;
      clearTimers();
      if (typeof window !== "undefined" && "speechSynthesis" in window) {
        window.speechSynthesis.cancel();
      }
    };
  }, [clearTimers]);

  // Triggered whenever user clicks Top News or a Short's audio icon
  const lastSignalRef = useRef(0);
  useEffect(() => {
    if (autoPlaySignal > 0 && autoPlaySignal !== lastSignalRef.current) {
      lastSignalRef.current = autoPlaySignal;
      stopSpeech();
      setMinimized(false);
      setWordStart(0);
      setWordEnd(0);
      void loadAndSpeak();
    }
  }, [autoPlaySignal, loadAndSpeak, stopSpeech]);

  // Auto-scroll active YouTube Music-style lyric line into center focus
  const lastScrolledLineRef = useRef(-1);
  useEffect(() => {
    if (
      !minimized &&
      open &&
      activeLineIdx >= 0 &&
      activeLineIdx !== lastScrolledLineRef.current
    ) {
      lastScrolledLineRef.current = activeLineIdx;
      lineRefs.current[activeLineIdx]?.scrollIntoView({
        behavior: "smooth",
        block: "center",
      });
    }
  }, [activeLineIdx, minimized, open]);

  const handleTogglePlay = () => {
    if (isLoadingScript) return;
    if (isPlaying) {
      stopSpeech();
    } else {
      const activeLine = lyricLines[activeLineIdx];
      speakFromOffset({ charOffset: activeLine ? activeLine.charStart : 0 });
    }
  };

  const handleCycleSpeed = () => {
    const nextIdx = (rateIndex + 1) % SPEEDS.length;
    const nextSpeed = SPEEDS[nextIdx];
    playbackRateRef.current = nextSpeed;
    setRateIndex(nextIdx);
    updatePreferences({ audioSpeed: nextSpeed });

    if (isPlaying) {
      const activeLine = lyricLines[activeLineIdx];
      speakFromOffset({
        rate: nextSpeed,
        charOffset: activeLine ? activeLine.charStart : 0,
      });
    }
  };

  const handlePreviousLine = () => {
    if (lyricLines.length === 0) return;
    const prevIdx = Math.max(0, activeLineIdx - 1);
    speakFromOffset({ charOffset: lyricLines[prevIdx].charStart });
  };

  const handleNextLine = () => {
    if (lyricLines.length === 0) return;
    const nextIdx = activeLineIdx + 1;
    if (nextIdx < lyricLines.length) {
      speakFromOffset({ charOffset: lyricLines[nextIdx].charStart });
    } else {
      resetToTopAndStop();
    }
  };

  if (!open && !isPlaying) {
    return null;
  }

  const headerTitle = isSingle ? "Audio" : "Top News";

  // Compact sleek mini-player bar (exact match for Flutter AudioMiniPlayerBar)
  if (minimized) {
    return (
      <div
        onClick={() => setMinimized(false)}
        role="button"
        tabIndex={0}
        onKeyDown={(e) => {
          if (e.key === "Enter" || e.key === " ") setMinimized(false);
        }}
        className={`fixed bottom-[76px] left-1/2 z-40 flex w-[calc(100%-24px)] max-w-[416px] -translate-x-1/2 cursor-pointer items-center gap-2 rounded-[14px] border py-1.5 pl-3 pr-1.5 transition-colors ${
          isLight
            ? "border-slate-200 bg-white text-slate-900 shadow-[0_4px_14px_rgba(0,0,0,0.08)]"
            : isAmoled
            ? "border-white/12 bg-[#0B0B0C] text-white shadow-[0_4px_14px_rgba(0,0,0,0.6)]"
            : "border-white/10 bg-[#111A2E] text-white shadow-[0_4px_14px_rgba(0,0,0,0.35)]"
        }`}
      >
        <Headphones
          className={`h-4 w-4 shrink-0 ${
            isLight ? "text-blue-600" : "text-sky-400"
          }`}
        />
        <span className="min-w-0 flex-1 truncate text-[12.5px] font-semibold">
          {miniTitle}
        </span>
        <button
          type="button"
          onClick={(e) => {
            e.stopPropagation();
            handleTogglePlay();
          }}
          aria-label={isPlaying ? "Pause audio" : "Play audio"}
          className={`flex h-8 w-8 items-center justify-center rounded-full transition ${
            isLight ? "hover:bg-slate-100" : "hover:bg-white/10"
          }`}
        >
          {isPlaying ? (
            <Pause className="h-4 w-4" />
          ) : (
            <Play className="h-4 w-4 translate-x-0.5" />
          )}
        </button>
        <button
          type="button"
          onClick={(e) => {
            e.stopPropagation();
            stopSpeech();
            onClose();
          }}
          aria-label="Close mini-player"
          className={`flex h-8 w-8 items-center justify-center rounded-full transition ${
            isLight
              ? "text-slate-400 hover:bg-slate-100 hover:text-slate-700"
              : "text-slate-400 hover:bg-white/10 hover:text-white"
          }`}
        >
          <X className="h-[15px] w-[15px]" />
        </button>
      </div>
    );
  }

  return (
    <div
      onClick={() => {
        if (isPlaying) {
          setMinimized(true);
        } else {
          onClose();
        }
      }}
      className={`fixed inset-0 z-50 flex items-end justify-center ${
        isLight ? "bg-black/35" : "bg-black/65"
      }`}
    >
      <div
        onClick={(e) => e.stopPropagation()}
        className={`flex w-full max-w-[440px] flex-col rounded-t-[28px] border-t transition-colors ${
          isSingle ? "h-[54dvh] max-h-[460px]" : "h-[64dvh] max-h-[540px]"
        } ${
          isLight
            ? "border-slate-200 bg-[#F8FAFC] text-slate-900 shadow-[0_-12px_36px_rgba(15,23,42,0.16)]"
            : isAmoled
            ? "border-white/12 bg-black text-white shadow-[0_-12px_40px_rgba(0,0,0,0.9)]"
            : "border-white/10 bg-[#0B1120] text-white shadow-[0_-12px_40px_rgba(2,6,23,0.85)]"
        }`}
      >
        {/* Subtle drag handle */}
        <div className="flex justify-center pb-1.5 pt-2.5">
          <span
            className={`h-1 w-[38px] rounded-full ${
              isLight ? "bg-slate-300" : "bg-white/20"
            }`}
          />
        </div>

        {/* Minimal Header (Headphones + Top News / Audio + X) */}
        <div className="flex items-center justify-between pb-1.5 pl-[18px] pr-2.5">
          <div className="flex items-center gap-2">
            <Headphones className="h-[17px] w-[17px] stroke-[2]" />
            <h2 className="text-[16px] font-bold tracking-tight">
              {headerTitle}
            </h2>
          </div>

          <button
            type="button"
            onClick={() => {
              if (isPlaying) {
                setMinimized(true);
              } else {
                stopSpeech();
                onClose();
              }
            }}
            aria-label="Close audio sheet"
            className={`flex h-8 w-8 items-center justify-center rounded-full transition ${
              isLight
                ? "text-slate-500 hover:bg-slate-200/70 hover:text-slate-900"
                : "text-slate-400 hover:bg-white/10 hover:text-white"
            }`}
          >
            <X className="h-[18px] w-[18px]" />
          </button>
        </div>

        {/* Frameless Classic iOS 7 SiriWaveform */}
        <IOS7SiriWaveform isPlaying={isPlaying} isLight={isLight} />

        {/* ONE MERGED YOUTUBE MUSIC-STYLE LIVE LYRICS FLOW */}
        <div
          ref={lyricsScrollRef}
          className="dd-lyrics-mask flex-1 overflow-y-auto px-5 pb-16 pt-5 no-scrollbar"
        >
          {isLoadingScript ? (
            <div className="flex h-full items-center justify-center">
              <p
                className={`text-sm font-medium ${
                  isLight ? "text-slate-400" : "text-slate-500"
                }`}
              >
                Loading briefing...
              </p>
            </div>
          ) : !speechSupported ? (
            <p
              className={`mb-3 text-xs ${
                isLight ? "text-amber-700" : "text-amber-300"
              }`}
            >
              Audio playback is unavailable in this browser.
            </p>
          ) : lyricLines.length === 0 ? (
            <div className="flex h-full items-center justify-center">
              <p
                className={`text-sm ${
                  isLight ? "text-slate-400" : "text-slate-500"
                }`}
              >
                No audio queued.
              </p>
            </div>
          ) : (
            <div className="space-y-3.5">
              {lyricLines.map((line, index) => {
                const isCurrent = index === activeLineIdx;
                const isPast = activeLineIdx >= 0 && index < activeLineIdx;
                const localStart = Math.max(
                  0,
                  Math.min(line.text.length, wordStart - line.charStart)
                );
                const localEnd = Math.max(
                  0,
                  Math.min(line.text.length, wordEnd - line.charStart)
                );

                return (
                  <button
                    key={line.charStart}
                    ref={(el) => {
                      lineRefs.current[index] = el;
                    }}
                    type="button"
                    onClick={() =>
                      speakFromOffset({ charOffset: line.charStart })
                    }
                    className={`block w-full text-left tracking-[-0.015em] transition-all duration-200 ${
                      isCurrent
                        ? `text-[16.5px] font-bold leading-[1.48] ${
                            isLight ? "text-slate-900" : "text-white"
                          }`
                        : `text-[14.5px] font-medium leading-[1.48] ${
                            isLight
                              ? isPast
                                ? "text-slate-500/35 hover:text-slate-700"
                                : "text-slate-500/55 hover:text-slate-700"
                              : isPast
                              ? "text-slate-400/35 hover:text-slate-200"
                              : "text-slate-400/55 hover:text-slate-200"
                          }`
                    }`}
                  >
                    <LyricLineText
                      text={line.text}
                      highlightWord={isCurrent && isPlaying}
                      wordStart={localStart}
                      wordEnd={localEnd}
                      isLight={isLight}
                    />
                  </button>
                );
              })}
            </div>
          )}
        </div>

        {/* Minimal Clean Transport Bar */}
        <div
          className={`flex items-center justify-between border-t px-5 pb-4 pt-2.5 ${
            isLight ? "border-slate-200/80" : "border-white/[0.08]"
          }`}
        >
          <button
            type="button"
            onClick={handleCycleSpeed}
            className="w-11 text-left text-[12.5px] font-bold tabular-nums transition hover:opacity-75"
          >
            {playbackRate}x
          </button>

          <div className="flex items-center gap-3">
            {!isSingle && (
              <button
                type="button"
                onClick={handlePreviousLine}
                aria-label="Previous sentence"
                className={`flex h-9 w-9 items-center justify-center rounded-full transition active:scale-95 ${
                  isLight ? "hover:bg-slate-200/70" : "hover:bg-white/10"
                }`}
              >
                <SkipBack className="h-[18px] w-[18px]" />
              </button>
            )}

            <button
              type="button"
              disabled={!speechSupported || isLoadingScript || !scriptText}
              onClick={handleTogglePlay}
              aria-label={isPlaying ? "Pause" : "Play"}
              className={`flex h-11 w-11 items-center justify-center rounded-full transition active:scale-95 disabled:opacity-40 ${
                isLight
                  ? "bg-[#0F172A] text-white hover:bg-slate-800"
                  : "bg-white text-[#0F172A] hover:bg-slate-200"
              }`}
            >
              {isPlaying ? (
                <Pause className="h-[19px] w-[19px] fill-current" />
              ) : (
                <Play className="h-[19px] w-[19px] translate-x-0.5 fill-current" />
              )}
            </button>

            {!isSingle && (
              <button
                type="button"
                onClick={handleNextLine}
                aria-label="Next sentence"
                className={`flex h-9 w-9 items-center justify-center rounded-full transition active:scale-95 ${
                  isLight ? "hover:bg-slate-200/70" : "hover:bg-white/10"
                }`}
              >
                <SkipForward className="h-[18px] w-[18px]" />
              </button>
            )}
          </div>

          <div className="w-11" />
        </div>
      </div>
    </div>
  );
}
