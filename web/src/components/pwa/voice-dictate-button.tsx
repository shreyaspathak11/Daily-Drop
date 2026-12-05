"use client";

import { useEffect, useRef, useState } from "react";
import { Mic, MicOff } from "lucide-react";

import { usePreferences } from "@/components/settings/preferences-provider";
import {
  canProcessSpeechLocally,
  getSpeechRecognitionConstructor,
  resolveEnglishLang,
  type SpeechRecognitionInstance,
} from "@/lib/local-transcription";

interface VoiceDictateButtonProps {
  onTranscript: (text: string) => void;
  variant?: "icon" | "pill";
  className?: string;
}

export function VoiceDictateButton({
  onTranscript,
  variant = "icon",
  className = "",
}: VoiceDictateButtonProps) {
  const { preferences } = usePreferences();
  const isLight = preferences.theme === "light";
  const [supported, setSupported] = useState(false);
  const [listening, setListening] = useState(false);
  const [onDeviceActive, setOnDeviceActive] = useState(false);

  const recognitionRef = useRef<SpeechRecognitionInstance | null>(null);
  const emittedFinalUpToRef = useRef<number>(0);

  useEffect(() => {
    if (getSpeechRecognitionConstructor()) {
      setSupported(true);
    }
    return () => {
      recognitionRef.current?.stop();
    };
  }, []);

  if (!supported) {
    return null;
  }

  const startSession = (useLocal: boolean) => {
    const SpeechRec = getSpeechRecognitionConstructor();
    if (!SpeechRec) return;

    const lang = resolveEnglishLang();
    const recognition = new SpeechRec();
    recognition.continuous = true;
    recognition.interimResults = true;
    recognition.lang = lang;

    if (useLocal && "processLocally" in recognition) {
      recognition.processLocally = true;
    }

    emittedFinalUpToRef.current = 0;
    let receivedAnyWord = false;

    recognition.onresult = (event) => {
      const newlyFinalized: string[] = [];
      for (let i = Math.max(event.resultIndex, emittedFinalUpToRef.current); i < event.results.length; i += 1) {
        const res = event.results[i];
        const piece = res[0]?.transcript?.trim();
        if (piece) receivedAnyWord = true;
        if (res.isFinal && piece) {
          newlyFinalized.push(piece);
          emittedFinalUpToRef.current = i + 1;
        }
      }

      if (newlyFinalized.length > 0) {
        onTranscript(newlyFinalized.join(" "));
      }
    };

    recognition.onerror = (event) => {
      const code = (event?.error || "").toLowerCase();
      const localUnavailable =
        code === "language-not-supported" ||
        code === "service-not-allowed" ||
        code === "phrases-not-supported";

      // Transparently fall back to standard browser recognition if local pack fails
      if (useLocal && !receivedAnyWord && localUnavailable) {
        setOnDeviceActive(false);
        startSession(false);
        return;
      }

      setListening(false);
    };

    recognition.onend = () => {
      setListening(false);
    };

    recognitionRef.current = recognition;
    setOnDeviceActive(useLocal);
    setListening(true);
    try {
      recognition.start();
    } catch {
      if (useLocal) {
        setOnDeviceActive(false);
        startSession(false);
      } else {
        setListening(false);
      }
    }
  };

  const toggleListening = async () => {
    if (listening) {
      recognitionRef.current?.stop();
      setListening(false);
      return;
    }

    const lang = resolveEnglishLang();
    const localReady = await canProcessSpeechLocally(lang);
    startSession(localReady);
  };

  const labelTitle = listening
    ? onDeviceActive
      ? "Stop on-device voice transcription"
      : "Stop voice transcription"
    : "Voice-to-text transcription";

  if (variant === "pill") {
    return (
      <button
        type="button"
        onClick={() => void toggleListening()}
        title={labelTitle}
        aria-label={labelTitle}
        className={`inline-flex items-center gap-1.5 rounded-full border px-2.5 py-1 text-[11.5px] font-bold transition ${
          listening
            ? "animate-pulse border-rose-400/50 bg-rose-500/15 text-rose-500"
            : isLight
            ? "border-indigo-200 bg-indigo-50 text-indigo-600 hover:bg-indigo-100"
            : "border-sky-400/30 bg-sky-500/15 text-sky-300 hover:bg-sky-500/25"
        } ${className}`}
      >
        {listening ? (
          <MicOff className="h-3.5 w-3.5" />
        ) : (
          <Mic className="h-3.5 w-3.5" />
        )}
        <span>{listening ? "Listening..." : "Voice"}</span>
      </button>
    );
  }

  return (
    <button
      type="button"
      onClick={() => void toggleListening()}
      title={labelTitle}
      aria-label={labelTitle}
      className={`inline-flex items-center justify-center rounded-full border transition ${
        listening
          ? isLight
            ? "animate-pulse border-rose-400 bg-rose-50 text-rose-600"
            : "animate-pulse border-rose-400 bg-rose-500/25 text-rose-200"
          : isLight
          ? "border-slate-300 bg-white text-slate-600 hover:border-indigo-400 hover:text-indigo-600"
          : "border-white/10 bg-white/[0.04] text-slate-300 hover:border-cyan-400/40 hover:text-cyan-200"
      } ${className}`}
    >
      {listening ? <MicOff className="h-4 w-4" /> : <Mic className="h-4 w-4" />}
    </button>
  );
}
