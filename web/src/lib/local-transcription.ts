export interface SpeechRecognitionAlternativeLike {
  transcript: string;
}

export interface SpeechRecognitionResultLike {
  0: SpeechRecognitionAlternativeLike;
  isFinal: boolean;
}

export interface SpeechRecognitionEventLike {
  resultIndex: number;
  results: ArrayLike<SpeechRecognitionResultLike>;
}

export interface SpeechRecognitionErrorEventLike {
  error: string;
}

export interface SpeechRecognitionInstance {
  continuous: boolean;
  interimResults: boolean;
  lang: string;
  processLocally?: boolean;
  onresult: ((event: SpeechRecognitionEventLike) => void) | null;
  onerror: ((event: SpeechRecognitionErrorEventLike) => void) | null;
  onend: (() => void) | null;
  start: () => void;
  stop: () => void;
}

export interface SpeechRecognitionConstructor {
  new (): SpeechRecognitionInstance;
  available?: (options: {
    langs: string[];
    processLocally?: boolean;
  }) => Promise<"available" | "downloadable" | "downloading" | "unavailable">;
  install?: (options: {
    langs: string[];
    processLocally?: boolean;
  }) => Promise<boolean>;
}

export function getSpeechRecognitionConstructor(): SpeechRecognitionConstructor | null {
  if (typeof window === "undefined") return null;
  const w = window as unknown as {
    SpeechRecognition?: SpeechRecognitionConstructor;
    webkitSpeechRecognition?: SpeechRecognitionConstructor;
  };
  return w.SpeechRecognition ?? w.webkitSpeechRecognition ?? null;
}

export function resolveEnglishLang(): string {
  if (typeof navigator !== "undefined" && navigator.language?.toLowerCase().startsWith("en")) {
    return navigator.language;
  }
  return "en-US";
}

/**
 * Checks whether Chrome 139+ on-device speech recognition is ready for [lang],
 * triggering on-demand local pack installation if downloadable.
 */
export async function canProcessSpeechLocally(lang: string): Promise<boolean> {
  const Ctor = getSpeechRecognitionConstructor();
  if (!Ctor || typeof Ctor.available !== "function") {
    return false;
  }

  try {
    const status = await Ctor.available({ langs: [lang], processLocally: true });
    if (status === "available") return true;
    if (status === "downloadable" && typeof Ctor.install === "function") {
      const installed = await Ctor.install({ langs: [lang], processLocally: true });
      return Boolean(installed);
    }
  } catch {
    return false;
  }

  return false;
}
