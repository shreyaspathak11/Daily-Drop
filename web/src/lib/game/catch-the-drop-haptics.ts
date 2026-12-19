/**
 * Tactile haptic feedback engine for Catch the Drop (Web / Android PWA).
 * Uses navigator.vibrate when supported, failing silently on desktop/iOS Safari.
 */
export class CatchTheDropHaptics {
  private static vibrate(pattern: number | number[]): void {
    if (typeof navigator === "undefined" || typeof navigator.vibrate !== "function") {
      return;
    }
    try {
      navigator.vibrate(pattern);
    } catch {
      // Ignore vibration errors in restricted contexts
    }
  }

  /** Subtle click when grabbing/pulling a falling droplet */
  static grab(): void {
    this.vibrate(10);
  }

  /** Crisp ascending splash pulse on catching real news */
  static catchDrop(correct: boolean): void {
    this.vibrate(correct ? [18, 28, 36] : [55, 30, 55]);
  }

  /** Snappy double-pop when bursting a myth drop */
  static burstDrop(correct: boolean): void {
    this.vibrate(correct ? [26, 18, 22] : [60, 28, 50]);
  }

  /** Heavy dull thud when a drop hits the glass untouched */
  static miss(): void {
    this.vibrate([70]);
  }

  /** Micro-detent tick as the user rotates the 3D Story Wheel */
  static wheelTick(): void {
    this.vibrate(8);
  }

  /** Rising celebratory pattern when moving up the Top 10 Leaderboard */
  static rankClimb(): void {
    this.vibrate([16, 28, 22, 28, 34]);
  }

  /** Joyful completion cadence (extra sparkle for a full glass) */
  static victory(isPerfect: boolean): void {
    this.vibrate(isPerfect ? [20, 36, 28, 36, 40, 36, 65] : [18, 35, 32]);
  }

  /** Dramatic elemental surge when evolving to a new Storm Avatar rank */
  static evolve(): void {
    this.vibrate([24, 42, 34, 42, 52, 42, 88]);
  }
}

