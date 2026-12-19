export type DropActionOutcome = "caught" | "burst" | "missed";
export type GameThemeMode = "light" | "dark" | "amoled";

interface RippleTrailPoint {
  x: number;
  y: number;
  age: number;
}

interface HydroParticle {
  x: number;
  y: number;
  vx: number;
  vy: number;
  radius: number;
  color: string;
  life: number;
  maxLife: number;
  gravity: number;
}

interface ShockwaveRing {
  x: number;
  y: number;
  maxRadius: number;
  color: string;
  life: number;
  maxLife: number;
}

const BUBBLE_SEEDS = [
  { nx: 0.06, r: 3.0, phase: 0.05, speed: 0.12 },
  { nx: 0.16, r: 4.4, phase: 0.38, speed: 0.09 },
  { nx: 0.26, r: 2.2, phase: 0.72, speed: 0.14 },
  { nx: 0.39, r: 3.8, phase: 0.19, speed: 0.10 },
  { nx: 0.53, r: 2.6, phase: 0.61, speed: 0.13 },
  { nx: 0.66, r: 4.8, phase: 0.84, speed: 0.08 },
  { nx: 0.77, r: 3.2, phase: 0.27, speed: 0.11 },
  { nx: 0.88, r: 2.4, phase: 0.51, speed: 0.14 },
  { nx: 0.12, r: 2.0, phase: 0.91, speed: 0.10 },
  { nx: 0.60, r: 2.9, phase: 0.12, speed: 0.12 },
  { nx: 0.83, r: 4.1, phase: 0.66, speed: 0.09 },
  { nx: 0.32, r: 3.3, phase: 0.44, speed: 0.11 },
  { nx: 0.93, r: 2.8, phase: 0.21, speed: 0.12 },
];

function segmentIntersectsCircle(
  x1: number,
  y1: number,
  x2: number,
  y2: number,
  cx: number,
  cy: number,
  r: number
): boolean {
  const dx = x2 - x1;
  const dy = y2 - y1;
  const lenSq = dx * dx + dy * dy;
  if (lenSq < 0.0001) {
    return Math.hypot(x1 - cx, y1 - cy) <= r;
  }
  const t = Math.max(0, Math.min(1, ((cx - x1) * dx + (cy - y1) * dy) / lenSq));
  const closestX = x1 + t * dx;
  const closestY = y1 + t * dy;
  return Math.hypot(closestX - cx, closestY - cy) <= r;
}

/**
 * Daily Drop's signature 60fps HTML5 Canvas2D arcade physics engine:
 * - Permanently fixed bottom Crystal Drop Vessel (never moves).
 * - Progressive-speed gravity-falling glossy 3D news droplet with hydro slipstream.
 * - Aqua-Mist swipe arc with segment-circle hit detection that pops fake drops
 *   into concentric hydro-shockwave rings + radial water-mist droplets.
 * - Emerald hydro-stream pull-down catch into the fixed crystal glass + crown splash.
 * - Subtle screen impact shake & danger-zone glass rim pulse for real arcade tension.
 */
export class CatchTheDropCanvasEngine {
  private canvas: HTMLCanvasElement;
  private ctx: CanvasRenderingContext2D;
  private onRoundResolved: (outcome: DropActionOutcome) => void;
  private onDropMove: (pos: { x: number; y: number } | null) => void;
  private onDropGrab?: () => void;

  private rafId: number | null = null;
  private lastTs = 0;
  private width = 390;
  private height = 780;
  private time = 0;

  // Fixed crystal glass & screen impact physics
  private themeMode: GameThemeMode = "dark";
  private targetFill = 0.28;
  private currentFill = 0.28;
  private fullGlassOverflow = false;
  private overflowTimer = 0;
  private waveImpulse = 0;
  private glassCatchGlow = 0;
  private glassMissFlash = 0;
  private shakeIntensity = 0;

  // Active drop physics (base velocity + natural gravity acceleration)
  private isPlaying = false;
  private isPaused = false;
  private dropX = 195;
  private dropY = 160;
  private dropVy = 72;
  private dropGravity = 16;
  private readonly dropRadius = 33;

  // Pointer & Daily Drop hydro-ripple swipe state
  private pointerDown = false;
  private isPullingToGlass = false;
  private startX = 0;
  private startY = 0;
  private lastX = 0;
  private lastY = 0;
  private lastMoveTs = 0;
  private velX = 0;
  private velY = 0;
  private rippleTrail: RippleTrailPoint[] = [];

  // Particle & concentric shockwave pools
  private particles: HydroParticle[] = [];
  private rings: ShockwaveRing[] = [];

  constructor(
    canvas: HTMLCanvasElement,
    callbacks: {
      onRoundResolved: (outcome: DropActionOutcome) => void;
      onDropMove: (pos: { x: number; y: number } | null) => void;
      onDropGrab?: () => void;
    }
  ) {
    this.canvas = canvas;
    const ctx = canvas.getContext("2d");
    if (!ctx) throw new Error("2D canvas context unavailable");
    this.ctx = ctx;
    this.onRoundResolved = callbacks.onRoundResolved;
    this.onDropMove = callbacks.onDropMove;
    this.onDropGrab = callbacks.onDropGrab;
    this.resize();
  }

  private get glassWidth(): number {
    return Math.max(160, Math.min(210, this.width * 0.48));
  }

  private get glassHeight(): number {
    return Math.max(108, Math.min(138, this.height * 0.19));
  }

  private get glassBottomY(): number {
    return this.height - 28;
  }

  private get glassTopY(): number {
    return this.glassBottomY - this.glassHeight;
  }

  private get glassCenterX(): number {
    return this.width * 0.5;
  }

  private get spawnY(): number {
    return Math.max(140, Math.min(188, this.height * 0.23));
  }

  public resize(): void {
    const rect = this.canvas.getBoundingClientRect();
    if (rect.width <= 0 || rect.height <= 0) return;
    const dpr = Math.min(window.devicePixelRatio || 1, 2);
    this.width = rect.width;
    this.height = rect.height;
    this.canvas.width = Math.round(rect.width * dpr);
    this.canvas.height = Math.round(rect.height * dpr);
    this.ctx.setTransform(dpr, 0, 0, dpr, 0, 0);
  }

  public start(): void {
    if (this.rafId !== null) return;
    this.lastTs = performance.now();
    const loop = (now: number) => {
      const dt = Math.min(0.05, Math.max(0, (now - this.lastTs) / 1000));
      this.lastTs = now;
      this.update(dt);
      this.render();
      this.rafId = requestAnimationFrame(loop);
    };
    this.rafId = requestAnimationFrame(loop);
  }

  public destroy(): void {
    if (this.rafId !== null) {
      cancelAnimationFrame(this.rafId);
      this.rafId = null;
    }
  }

  public setFillRatio(ratio: number): void {
    const next = Math.max(0.18, Math.min(0.96, ratio));
    if (next > this.targetFill + 0.02) {
      this.waveImpulse = Math.max(this.waveImpulse, 0.85);
    }
    this.targetFill = next;
  }

  public setFullGlassOverflow(enabled: boolean): void {
    this.fullGlassOverflow = enabled;
    if (enabled) {
      this.targetFill = 0.96;
      this.waveImpulse = 1.0;
    }
  }

  public setThemeMode(mode: GameThemeMode): void {
    this.themeMode = mode;
  }

  public setPaused(paused: boolean): void {
    this.isPaused = paused;
  }

  public spawnDrop(durationSeconds = 5.6): void {
    this.resize();
    this.isPlaying = true;
    this.pointerDown = false;
    this.isPullingToGlass = false;
    this.rippleTrail = [];
    this.dropX = this.width * 0.5;
    this.dropY = this.spawnY;

    const travel = Math.max(150, this.glassTopY - 6 - this.spawnY);
    const t = Math.max(4.2, Math.min(7.0, durationSeconds));
    this.dropGravity = (travel * 0.34) / (0.5 * t * t);
    this.dropVy = (travel * 0.66) / t;
    this.onDropMove({ x: this.dropX, y: this.dropY });
  }

  public setIdleMode(fillRatio?: number): void {
    this.isPlaying = false;
    this.pointerDown = false;
    this.isPullingToGlass = false;
    this.rippleTrail = [];
    this.onDropMove(null);
    if (typeof fillRatio === "number") {
      this.setFillRatio(fillRatio);
    }
  }

  public handlePointerDown(x: number, y: number): void {
    if (!this.isPlaying || this.isPaused) return;
    this.pointerDown = true;
    this.isPullingToGlass = false;
    this.startX = x;
    this.startY = y;
    this.lastX = x;
    this.lastY = y;
    this.velX = 0;
    this.velY = 0;
    this.lastMoveTs = performance.now();
    this.rippleTrail.push({ x, y, age: 0 });
  }

  public handlePointerMove(x: number, y: number): void {
    if (!this.isPlaying || this.isPaused || !this.pointerDown) return;
    const now = performance.now();
    const dt = Math.max(0.008, (now - this.lastMoveTs) / 1000);
    const prevX = this.lastX;
    const prevY = this.lastY;
    const stepX = x - prevX;
    const stepY = y - prevY;
    const totalX = x - this.startX;
    const totalY = y - this.startY;
    this.velX = stepX / dt;
    this.velY = stepY / dt;
    this.lastX = x;
    this.lastY = y;
    this.lastMoveTs = now;

    // 1) Pull downward toward fixed crystal glass -> hydro-stream catch
    if (
      !this.isPullingToGlass &&
      totalY > 18 &&
      totalY > Math.abs(totalX) * 1.12
    ) {
      const distFromDrop = Math.hypot(
        this.startX - this.dropX,
        this.startY - this.dropY
      );
      if (distFromDrop < 145 || totalY > 32) {
        this.isPullingToGlass = true;
        this.rippleTrail = [];
        this.onDropGrab?.();
      }
    }

    if (this.isPullingToGlass) {
      this.dropX = Math.max(
        this.width * 0.22,
        Math.min(this.width * 0.78, this.dropX + stepX * 0.35)
      );
      this.dropY = Math.max(
        this.spawnY * 0.8,
        Math.min(this.glassTopY + 12, this.dropY + Math.max(0, stepY * 1.2))
      );
      this.onDropMove({ x: this.dropX, y: this.dropY });

      if (this.dropY >= this.glassTopY - 12) {
        this.triggerCatch();
      }
      return;
    }

    // 2) Swipe across drop -> Aqua-Mist hydro-ripple arc & pop burst on collision
    this.rippleTrail.push({ x, y, age: 0 });
    if (this.rippleTrail.length > 22) {
      this.rippleTrail.shift();
    }

    const hitDrop = segmentIntersectsCircle(
      prevX,
      prevY,
      x,
      y,
      this.dropX,
      this.dropY,
      this.dropRadius + 24
    );
    const stepDist = Math.hypot(stepX, stepY);
    if (
      hitDrop &&
      (stepDist > 6.5 || Math.abs(totalX) > 36) &&
      Math.abs(totalX) >= Math.abs(totalY) * 0.55
    ) {
      this.triggerPopBurst();
    }
  }

  public handlePointerUp(): void {
    if (!this.isPlaying || this.isPaused) {
      this.pointerDown = false;
      this.isPullingToGlass = false;
      return;
    }
    const totalX = this.lastX - this.startX;
    const totalY = this.lastY - this.startY;
    const wasPulling = this.isPullingToGlass;
    this.pointerDown = false;
    this.isPullingToGlass = false;

    if (
      (wasPulling && totalY >= 56) ||
      (this.velY > 420 && this.velY > Math.abs(this.velX) * 1.1)
    ) {
      this.triggerCatch();
      return;
    }

    if (Math.abs(totalX) >= 72 && Math.abs(totalX) > Math.abs(totalY) * 1.15) {
      this.triggerPopBurst();
    }
  }

  private triggerCatch(): void {
    if (!this.isPlaying) return;
    this.isPlaying = false;
    this.pointerDown = false;
    this.isPullingToGlass = false;
    this.onDropMove(null);

    this.waveImpulse = 1.0;
    this.shakeIntensity = 3.2;
    this.rings.push({
      x: this.glassCenterX,
      y: this.glassTopY + 6,
      maxRadius: this.glassWidth * 0.52,
      color: "#34D399",
      life: 0.48,
      maxLife: 0.48,
    });
    this.spawnWaterSplash(this.glassCenterX, this.glassTopY + 12);
    this.onRoundResolved("caught");
  }

  private triggerPopBurst(): void {
    if (!this.isPlaying) return;
    this.isPlaying = false;
    this.pointerDown = false;
    this.isPullingToGlass = false;
    const cx = this.dropX;
    const cy = this.dropY;
    this.onDropMove(null);

    this.shakeIntensity = 4.6;
    this.rings.push(
      {
        x: cx,
        y: cy,
        maxRadius: 96,
        color: "#67E8F9",
        life: 0.44,
        maxLife: 0.44,
      },
      {
        x: cx,
        y: cy,
        maxRadius: 132,
        color: "#F472B6",
        life: 0.56,
        maxLife: 0.56,
      }
    );
    this.spawnPopMistBurst(cx, cy);
    this.onRoundResolved("burst");
  }

  private triggerMissedAtGlass(): void {
    if (!this.isPlaying) return;
    this.isPlaying = false;
    this.pointerDown = false;
    this.isPullingToGlass = false;
    this.onDropMove(null);

    this.glassMissFlash = 1.0;
    this.waveImpulse = 0.6;
    this.shakeIntensity = 5.2;
    this.rings.push({
      x: this.glassCenterX,
      y: this.glassTopY + 4,
      maxRadius: this.glassWidth * 0.56,
      color: "#FB7185",
      life: 0.45,
      maxLife: 0.45,
    });
    this.spawnMissSplash(this.glassCenterX, this.glassTopY + 10);
    this.onRoundResolved("missed");
  }

  private spawnWaterSplash(x: number, y: number): void {
    const colors = ["#E0F9FF", "#67E8F9", "#38BDF8", "#34D399"];
    for (let i = 0; i < 28; i += 1) {
      const spread = (Math.random() - 0.5) * 2.1;
      const speed = 165 + Math.random() * 220;
      this.particles.push({
        x: x + (Math.random() - 0.5) * 34,
        y,
        vx: Math.sin(spread) * speed,
        vy: -Math.abs(Math.cos(spread * 0.6)) * speed - 68,
        radius: 2.6 + Math.random() * 3.8,
        color: colors[i % colors.length],
        life: 0.7 + Math.random() * 0.25,
        maxLife: 0.95,
        gravity: 580,
      });
    }
  }

  private spawnPopMistBurst(x: number, y: number): void {
    const colors = ["#E0F9FF", "#67E8F9", "#38BDF8", "#F472B6", "#C084FC"];
    for (let i = 0; i < 36; i += 1) {
      const angle = (i / 36) * Math.PI * 2 + Math.random() * 0.18;
      const speed = 110 + Math.random() * 270;
      this.particles.push({
        x,
        y,
        vx: Math.cos(angle) * speed,
        vy: Math.sin(angle) * speed,
        radius: 2.2 + Math.random() * 4.2,
        color: colors[i % colors.length],
        life: 0.52 + Math.random() * 0.3,
        maxLife: 0.82,
        gravity: 210,
      });
    }
  }

  private spawnMissSplash(x: number, y: number): void {
    const colors = ["#FB7185", "#FDA4AF", "#F97316"];
    for (let i = 0; i < 16; i += 1) {
      const spread = (Math.random() - 0.5) * 2.0;
      const speed = 95 + Math.random() * 145;
      this.particles.push({
        x: x + (Math.random() - 0.5) * 28,
        y,
        vx: Math.sin(spread) * speed,
        vy: -Math.abs(Math.cos(spread * 0.5)) * speed - 35,
        radius: 2.4 + Math.random() * 2.6,
        color: colors[i % colors.length],
        life: 0.55,
        maxLife: 0.55,
        gravity: 480,
      });
    }
  }

  private update(dt: number): void {
    this.time += dt;
    this.currentFill += (this.targetFill - this.currentFill) * Math.min(1, dt * 4.5);
    this.waveImpulse = Math.max(0, this.waveImpulse - dt * 1.45);
    this.glassMissFlash = Math.max(0, this.glassMissFlash - dt * 1.8);
    this.shakeIntensity = Math.max(0, this.shakeIntensity - dt * 26);
    const targetGlow = this.isPullingToGlass ? 1 : 0;
    this.glassCatchGlow += (targetGlow - this.glassCatchGlow) * Math.min(1, dt * 8);

    for (let i = this.rippleTrail.length - 1; i >= 0; i -= 1) {
      this.rippleTrail[i].age += dt;
      if (this.rippleTrail[i].age > 0.22) {
        this.rippleTrail.splice(i, 1);
      }
    }

    if (this.isPlaying && !this.isPaused && !this.isPullingToGlass) {
      this.dropVy += this.dropGravity * dt;
      this.dropY += this.dropVy * dt;
      this.onDropMove({ x: this.dropX, y: this.dropY });

      if (this.dropY >= this.glassTopY - 4) {
        this.triggerMissedAtGlass();
      }
    }

    if (this.fullGlassOverflow) {
      this.overflowTimer += dt;
      if (this.overflowTimer >= 0.14) {
        this.overflowTimer = 0;
        const sparkleColors = ["#FDE68A", "#67E8F9", "#38BDF8", "#34D399"];
        const rimLeft = this.glassCenterX - this.glassWidth * 0.42;
        const px = rimLeft + Math.random() * (this.glassWidth * 0.84);
        this.particles.push({
          x: px,
          y: this.glassTopY + 4,
          vx: (Math.random() - 0.5) * 72,
          vy: -65 - Math.random() * 80,
          radius: 2.0 + Math.random() * 2.4,
          color: sparkleColors[Math.floor(Math.random() * sparkleColors.length)],
          life: 0.72 + Math.random() * 0.35,
          maxLife: 1.05,
          gravity: 165,
        });
      }
    }

    for (let i = this.rings.length - 1; i >= 0; i -= 1) {
      this.rings[i].life -= dt;
      if (this.rings[i].life <= 0) this.rings.splice(i, 1);
    }

    for (let i = this.particles.length - 1; i >= 0; i -= 1) {
      const p = this.particles[i];
      p.x += p.vx * dt;
      p.y += p.vy * dt;
      p.vy += p.gravity * dt;
      p.life -= dt;
      if (p.life <= 0) this.particles.splice(i, 1);
    }
  }

  private traceTeardrop(
    ctx: CanvasRenderingContext2D,
    cx: number,
    cy: number,
    r: number
  ): void {
    const topY = cy - r * 1.25;
    const bottomY = cy + r * 0.92;
    ctx.beginPath();
    ctx.moveTo(cx, topY);
    ctx.bezierCurveTo(cx, topY, cx + r * 0.95, cy - r * 0.05, cx + r * 0.95, cy + r * 0.30);
    ctx.bezierCurveTo(cx + r * 0.95, bottomY, cx + r * 0.48, bottomY, cx, bottomY);
    ctx.bezierCurveTo(cx - r * 0.48, bottomY, cx - r * 0.95, bottomY, cx - r * 0.95, cy + r * 0.30);
    ctx.bezierCurveTo(cx - r * 0.95, cy - r * 0.05, cx, topY, cx, topY);
    ctx.closePath();
  }

  private render(): void {
    const ctx = this.ctx;
    ctx.clearRect(0, 0, this.width, this.height);

    ctx.save();
    if (this.shakeIntensity > 0.1) {
      const sx = (Math.random() - 0.5) * 2 * this.shakeIntensity;
      const sy = (Math.random() - 0.5) * 2 * this.shakeIntensity;
      ctx.translate(sx, sy);
    }

    // 1. Ambient rising bokeh ocean bubbles
    const isLight = this.themeMode === "light";
    for (const b of BUBBLE_SEEDS) {
      const t = (this.time * b.speed + b.phase) % 1;
      const y = this.height * (1.04 - t * 1.08);
      const drift = Math.sin(t * Math.PI * 2 + b.phase * 8) * 6;
      const x = this.width * b.nx + drift;
      const alpha = Math.max(0, Math.sin(t * Math.PI)) * (isLight ? 0.34 : 0.3);
      ctx.fillStyle = isLight
        ? `rgba(14, 165, 233, ${alpha.toFixed(3)})`
        : `rgba(125, 211, 252, ${alpha.toFixed(3)})`;
      ctx.beginPath();
      ctx.arc(x, y, b.r, 0, Math.PI * 2);
      ctx.fill();
    }

    // 2. Permanently fixed bottom Crystal Vessel
    this.renderFixedGlass(ctx);

    // 3. Active falling droplet + hydro wake or emerald pull-stream
    if (this.isPlaying) {
      if (this.isPullingToGlass) {
        const beamGrad = ctx.createLinearGradient(
          this.dropX,
          this.dropY,
          this.glassCenterX,
          this.glassTopY
        );
        beamGrad.addColorStop(0, "rgba(52, 211, 153, 0.55)");
        beamGrad.addColorStop(1, "rgba(16, 185, 129, 0.06)");
        ctx.strokeStyle = beamGrad;
        ctx.lineWidth = 3.2;
        ctx.lineCap = "round";
        ctx.beginPath();
        ctx.moveTo(this.dropX, this.dropY + this.dropRadius * 0.6);
        ctx.lineTo(this.glassCenterX, this.glassTopY + 4);
        ctx.stroke();
      } else {
        const wakeGrad = ctx.createLinearGradient(
          this.dropX,
          this.dropY - this.dropRadius * 2.4,
          this.dropX,
          this.dropY - this.dropRadius * 0.9
        );
        wakeGrad.addColorStop(0, "rgba(56, 189, 248, 0)");
        wakeGrad.addColorStop(1, "rgba(103, 232, 249, 0.34)");
        ctx.strokeStyle = wakeGrad;
        ctx.lineWidth = 2;
        ctx.lineCap = "round";
        ctx.beginPath();
        ctx.moveTo(this.dropX - 11, this.dropY - this.dropRadius * 2.1);
        ctx.lineTo(this.dropX - 9, this.dropY - this.dropRadius * 1.05);
        ctx.moveTo(this.dropX + 11, this.dropY - this.dropRadius * 2.1);
        ctx.lineTo(this.dropX + 9, this.dropY - this.dropRadius * 1.05);
        ctx.stroke();
      }
      this.renderFallingDroplet(ctx, this.dropX, this.dropY, this.dropRadius);
    }

    // 4. Concentric hydro-shockwave rings
    for (const ring of this.rings) {
      const t = Math.max(0, Math.min(1, 1 - ring.life / ring.maxLife));
      const eased = 1 - Math.pow(1 - t, 2.5);
      const radius = 14 + ring.maxRadius * eased;
      const alpha = Math.max(0, 1 - t);
      ctx.save();
      ctx.globalAlpha = 0.85 * alpha;
      ctx.strokeStyle = ring.color;
      ctx.lineWidth = Math.max(0.6, 3.4 * alpha);
      ctx.beginPath();
      ctx.arc(ring.x, ring.y, radius, 0, Math.PI * 2);
      ctx.stroke();
      ctx.restore();
    }

    // 5. Splash & water-mist particles
    for (const p of this.particles) {
      const alpha = Math.max(0, Math.min(1, p.life / p.maxLife));
      ctx.globalAlpha = alpha;
      ctx.fillStyle = p.color;
      ctx.beginPath();
      ctx.arc(p.x, p.y, p.radius * (0.4 + alpha * 0.6), 0, Math.PI * 2);
      ctx.fill();
    }
    ctx.globalAlpha = 1;

    // 6. Signature Daily Drop Aqua-Mist hydro-ripple swipe arc
    if (this.rippleTrail.length >= 2) {
      ctx.lineCap = "round";
      for (let i = 1; i < this.rippleTrail.length; i += 1) {
        const prev = this.rippleTrail[i - 1];
        const curr = this.rippleTrail[i];
        const progress = i / this.rippleTrail.length;
        const fade = Math.max(0, 1 - curr.age / 0.22);
        const w = progress * 8.5 * fade;
        if (w <= 0.4) continue;

        ctx.save();
        ctx.shadowColor = isLight
          ? "rgba(2, 132, 199, 0.7)"
          : "rgba(56, 189, 248, 0.85)";
        ctx.shadowBlur = 12;
        ctx.strokeStyle = isLight
          ? `rgba(2, 132, 199, ${(0.55 * fade).toFixed(3)})`
          : `rgba(56, 189, 248, ${(0.48 * fade).toFixed(3)})`;
        ctx.lineWidth = w * 2.0;
        ctx.beginPath();
        ctx.moveTo(prev.x, prev.y);
        ctx.lineTo(curr.x, curr.y);
        ctx.stroke();

        ctx.shadowBlur = 0;
        ctx.strokeStyle = isLight
          ? `rgba(14, 165, 233, ${(0.95 * fade).toFixed(3)})`
          : `rgba(224, 249, 255, ${(0.92 * fade).toFixed(3)})`;
        ctx.lineWidth = w * 0.65;
        ctx.beginPath();
        ctx.moveTo(prev.x, prev.y);
        ctx.lineTo(curr.x, curr.y);
        ctx.stroke();

        if (i % 3 === 0 && fade > 0.35) {
          ctx.fillStyle = isLight
            ? `rgba(2, 132, 199, ${(0.75 * fade).toFixed(3)})`
            : `rgba(103, 232, 249, ${(0.7 * fade).toFixed(3)})`;
          ctx.beginPath();
          ctx.arc(curr.x, curr.y + (i % 2 === 0 ? 5 : -5), 1.8 * fade, 0, Math.PI * 2);
          ctx.fill();
        }
        ctx.restore();
      }
    }

    ctx.restore();
  }

  private renderFixedGlass(ctx: CanvasRenderingContext2D): void {
    const w = this.glassWidth;
    const h = this.glassHeight;
    const left = this.glassCenterX - w * 0.5;
    const topY = this.glassTopY;
    const bottomY = this.glassBottomY;
    const leftTop = left + w * 0.06;
    const rightTop = left + w * 0.94;
    const leftBottom = left + w * 0.17;
    const rightBottom = left + w * 0.83;

    // Danger-zone urgency pulse when untouched drop nears the rim
    let urgency = 0;
    if (this.isPlaying && !this.isPullingToGlass) {
      const span = Math.max(1, this.glassTopY - this.spawnY);
      const progress = Math.max(0, Math.min(1, (this.dropY - this.spawnY) / span));
      if (progress > 0.72) {
        urgency =
          ((progress - 0.72) / 0.28) *
          (0.65 + 0.35 * Math.abs(Math.sin(this.time * 16)));
      }
    }

    ctx.save();
    const glowGrad = ctx.createRadialGradient(
      this.glassCenterX,
      bottomY - h * 0.1,
      8,
      this.glassCenterX,
      bottomY - h * 0.1,
      w * 0.62
    );
    if (this.glassMissFlash > 0.1) {
      glowGrad.addColorStop(0, `rgba(251, 113, 133, ${(0.44 * this.glassMissFlash).toFixed(3)})`);
    } else if (this.fullGlassOverflow) {
      glowGrad.addColorStop(0, "rgba(250, 204, 21, 0.42)");
    } else if (this.glassCatchGlow > 0.1) {
      glowGrad.addColorStop(0, "rgba(52, 211, 153, 0.40)");
    } else if (urgency > 0.05) {
      glowGrad.addColorStop(0, `rgba(251, 146, 60, ${(0.38 * urgency).toFixed(3)})`);
    } else {
      glowGrad.addColorStop(0, "rgba(34, 211, 238, 0.28)");
    }
    glowGrad.addColorStop(1, "rgba(0,0,0,0)");
    ctx.fillStyle = glowGrad;
    ctx.fillRect(left - 30, topY - 10, w + 60, h + 40);
    ctx.restore();

    const traceGlass = () => {
      ctx.beginPath();
      ctx.moveTo(leftTop, topY);
      ctx.lineTo(leftBottom, bottomY - h * 0.12);
      ctx.quadraticCurveTo(leftBottom, bottomY, leftBottom + w * 0.14, bottomY);
      ctx.lineTo(rightBottom - w * 0.14, bottomY);
      ctx.quadraticCurveTo(rightBottom, bottomY, rightBottom, bottomY - h * 0.12);
      ctx.lineTo(rightTop, topY);
      ctx.closePath();
    };

    ctx.save();
    traceGlass();
    ctx.clip();

    const isLight = this.themeMode === "light";
    const backing = ctx.createLinearGradient(this.glassCenterX, topY, this.glassCenterX, bottomY);
    backing.addColorStop(0, isLight ? "rgba(255,255,255,0.52)" : "rgba(255,255,255,0.08)");
    backing.addColorStop(1, isLight ? "rgba(186,230,253,0.38)" : "rgba(14,165,233,0.12)");
    ctx.fillStyle = backing;
    ctx.fillRect(left, topY, w, h);

    const usableH = (bottomY - topY) * 0.86;
    const surfaceY = bottomY - usableH * this.currentFill;
    const waveAmp = 3.5 + this.waveImpulse * 6.5;

    ctx.beginPath();
    ctx.moveTo(left - 8, bottomY + 8);
    const steps = 28;
    for (let i = 0; i <= steps; i += 1) {
      const t = i / steps;
      const px = left + w * t;
      const py =
        surfaceY +
        Math.sin(t * Math.PI * 2.2 + this.time * 3.4) * waveAmp +
        Math.cos(t * Math.PI * 3.4 - this.time * 2.8) * (waveAmp * 0.35);
      ctx.lineTo(px, py);
    }
    ctx.lineTo(left + w + 8, bottomY + 8);
    ctx.closePath();

    const liqGrad = ctx.createLinearGradient(
      this.glassCenterX,
      surfaceY - 8,
      this.glassCenterX,
      bottomY + 6
    );
    liqGrad.addColorStop(0, "rgba(103, 232, 249, 0.90)");
    liqGrad.addColorStop(0.55, "rgba(6, 182, 212, 0.93)");
    liqGrad.addColorStop(1, "rgba(2, 132, 199, 0.96)");
    ctx.fillStyle = liqGrad;
    ctx.fill();

    ctx.beginPath();
    for (let i = 0; i <= steps; i += 1) {
      const t = i / steps;
      const px = left + w * t;
      const py = surfaceY + Math.sin(t * Math.PI * 2.2 + this.time * 3.4) * waveAmp;
      if (i === 0) ctx.moveTo(px, py);
      else ctx.lineTo(px, py);
    }
    ctx.strokeStyle = "rgba(224, 249, 255, 0.92)";
    ctx.lineWidth = 2.4;
    ctx.stroke();

    ctx.fillStyle = "rgba(255, 255, 255, 0.42)";
    for (let i = 0; i < 6; i += 1) {
      const bt = (this.time * 0.25 + i * 0.17) % 1;
      const bx = left + w * (0.26 + i * 0.095);
      const by = bottomY - (bottomY - surfaceY) * bt;
      if (by > surfaceY + 4) {
        ctx.beginPath();
        ctx.arc(bx, by, 1.6 + (i % 3) * 0.65, 0, Math.PI * 2);
        ctx.fill();
      }
    }
    ctx.restore();

    const rimStroke =
      this.glassMissFlash > 0.1
        ? `rgba(244, 63, 94, ${(0.6 + this.glassMissFlash * 0.4).toFixed(3)})`
        : this.fullGlassOverflow
        ? "rgba(250, 204, 21, 0.85)"
        : this.glassCatchGlow > 0.05
        ? `rgba(16, 185, 129, ${(0.6 + this.glassCatchGlow * 0.4).toFixed(3)})`
        : urgency > 0.05
        ? `rgba(249, 115, 22, ${(0.55 + urgency * 0.45).toFixed(3)})`
        : isLight
        ? "rgba(15, 23, 42, 0.28)"
        : "rgba(255, 255, 255, 0.45)";

    traceGlass();
    ctx.strokeStyle = rimStroke;
    ctx.lineWidth = 1.7 + this.glassCatchGlow * 1.1 + urgency * 0.9;
    ctx.stroke();

    ctx.beginPath();
    ctx.ellipse(this.glassCenterX, topY + 1, (rightTop - leftTop) / 2, 5.5, 0, 0, Math.PI * 2);
    ctx.strokeStyle = rimStroke;
    ctx.lineWidth = 1.5 + this.glassCatchGlow * 1.1 + urgency * 0.9;
    ctx.stroke();

    ctx.strokeStyle = isLight ? "rgba(255,255,255,0.72)" : "rgba(255,255,255,0.28)";
    ctx.lineWidth = 3.0;
    ctx.lineCap = "round";
    ctx.beginPath();
    ctx.moveTo(leftTop + w * 0.07, topY + h * 0.11);
    ctx.lineTo(leftBottom + w * 0.05, bottomY - h * 0.16);
    ctx.stroke();

    ctx.strokeStyle = isLight ? "rgba(255,255,255,0.45)" : "rgba(255,255,255,0.16)";
    ctx.lineWidth = 1.8;
    ctx.beginPath();
    ctx.moveTo(rightTop - w * 0.06, topY + h * 0.14);
    ctx.lineTo(rightBottom - w * 0.05, bottomY - h * 0.22);
    ctx.stroke();
  }

  private renderFallingDroplet(
    ctx: CanvasRenderingContext2D,
    cx: number,
    cy: number,
    r: number
  ): void {
    ctx.save();
    ctx.shadowColor = this.isPullingToGlass
      ? "rgba(52, 211, 153, 0.85)"
      : "rgba(56, 189, 248, 0.65)";
    ctx.shadowBlur = 18;

    const grad = ctx.createRadialGradient(
      cx - r * 0.28,
      cy - r * 0.2,
      2,
      cx,
      cy,
      r * 1.35
    );
    if (this.isPullingToGlass) {
      grad.addColorStop(0, "#ECFDF5");
      grad.addColorStop(0.55, "#34D399");
      grad.addColorStop(1, "#0284C7");
    } else {
      grad.addColorStop(0, "#F0FDFF");
      grad.addColorStop(0.55, "#38BDF8");
      grad.addColorStop(1, "#0369A1");
    }

    this.traceTeardrop(ctx, cx, cy, r);
    ctx.fillStyle = grad;
    ctx.fill();

    ctx.shadowBlur = 0;
    ctx.strokeStyle = "rgba(255, 255, 255, 0.72)";
    ctx.lineWidth = 1.6;
    ctx.stroke();

    ctx.translate(cx - r * 0.28, cy + r * 0.12);
    ctx.rotate(-0.3);
    ctx.fillStyle = "rgba(255, 255, 255, 0.72)";
    ctx.beginPath();
    ctx.ellipse(0, 0, r * 0.16, r * 0.31, 0, 0, Math.PI * 2);
    ctx.fill();
    ctx.restore();
  }
}
