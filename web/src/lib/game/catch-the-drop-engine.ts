export type DropActionOutcome = "caught" | "burst" | "missed";

interface BladePoint {
  x: number;
  y: number;
  age: number;
}

interface Particle {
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

interface DropHalf {
  x: number;
  y: number;
  vx: number;
  vy: number;
  angle: number;
  vAngle: number;
  life: number;
  isLeft: boolean;
}

const BUBBLE_SEEDS = [
  { nx: 0.08, r: 3.0, phase: 0.05, speed: 0.11 },
  { nx: 0.18, r: 4.4, phase: 0.38, speed: 0.09 },
  { nx: 0.28, r: 2.2, phase: 0.72, speed: 0.13 },
  { nx: 0.41, r: 3.6, phase: 0.19, speed: 0.10 },
  { nx: 0.55, r: 2.5, phase: 0.61, speed: 0.12 },
  { nx: 0.68, r: 4.8, phase: 0.84, speed: 0.08 },
  { nx: 0.79, r: 3.1, phase: 0.27, speed: 0.11 },
  { nx: 0.89, r: 2.4, phase: 0.51, speed: 0.13 },
  { nx: 0.14, r: 2.0, phase: 0.91, speed: 0.10 },
  { nx: 0.62, r: 2.8, phase: 0.12, speed: 0.12 },
  { nx: 0.84, r: 4.0, phase: 0.66, speed: 0.09 },
  { nx: 0.34, r: 3.2, phase: 0.44, speed: 0.10 },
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
 * 60fps HTML5 Canvas2D Physics Engine matching CatchTheDropFlameGame 1:1:
 * - Permanently fixed bottom Crystal Tumbler Glass (never moves).
 * - Automatic gravity-falling glossy 3D droplet.
 * - Real Fruit-Ninja glowing katana blade trail + segment-circle slice collision
 *   splitting the droplet into 2 spinning halves + starburst particles.
 * - Tactile drag-down-to-glass catch physics + liquid crown splash particles.
 * - Reaching the fixed glass untouched -> MISSED.
 */
export class CatchTheDropCanvasEngine {
  private canvas: HTMLCanvasElement;
  private ctx: CanvasRenderingContext2D;
  private onRoundResolved: (outcome: DropActionOutcome) => void;
  private onDropMove: (pos: { x: number; y: number } | null) => void;

  private rafId: number | null = null;
  private lastTs = 0;
  private width = 380;
  private height = 660;
  private time = 0;

  // Fixed crystal glass fill & glow physics
  private targetFill = 0.28;
  private currentFill = 0.28;
  private waveImpulse = 0;
  private glassCatchGlow = 0;
  private glassMissFlash = 0;

  // Active drop physics
  private isPlaying = false;
  private isPaused = false;
  private dropX = 190;
  private dropY = 150;
  private fallSpeed = 48;
  private readonly dropRadius = 31;

  // Pointer & Fruit-Ninja blade state
  private pointerDown = false;
  private isDraggingToCatch = false;
  private startX = 0;
  private startY = 0;
  private lastX = 0;
  private lastY = 0;
  private lastMoveTs = 0;
  private velX = 0;
  private velY = 0;
  private bladeTrail: BladePoint[] = [];

  // Particle & sliced half pools
  private particles: Particle[] = [];
  private dropHalves: DropHalf[] = [];

  constructor(
    canvas: HTMLCanvasElement,
    callbacks: {
      onRoundResolved: (outcome: DropActionOutcome) => void;
      onDropMove: (pos: { x: number; y: number } | null) => void;
    }
  ) {
    this.canvas = canvas;
    const ctx = canvas.getContext("2d");
    if (!ctx) throw new Error("2D canvas context unavailable");
    this.ctx = ctx;
    this.onRoundResolved = callbacks.onRoundResolved;
    this.onDropMove = callbacks.onDropMove;
    this.resize();
  }

  private get glassWidth(): number {
    return Math.max(152, Math.min(196, this.width * 0.48));
  }

  private get glassHeight(): number {
    return Math.max(102, Math.min(128, this.height * 0.20));
  }

  private get glassBottomY(): number {
    return this.height - 18;
  }

  private get glassTopY(): number {
    return this.glassBottomY - this.glassHeight;
  }

  private get glassCenterX(): number {
    return this.width * 0.5;
  }

  private get spawnY(): number {
    return Math.max(132, Math.min(170, this.height * 0.24));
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
    this.targetFill = Math.max(0.18, Math.min(0.92, ratio));
  }

  public setPaused(paused: boolean): void {
    this.isPaused = paused;
  }

  public spawnDrop(durationSeconds = 8.5): void {
    this.resize();
    this.isPlaying = true;
    this.pointerDown = false;
    this.isDraggingToCatch = false;
    this.bladeTrail = [];
    this.dropHalves = [];
    this.dropX = this.width * 0.5;
    this.dropY = this.spawnY;
    const travel = Math.max(120, this.glassTopY - 8 - this.spawnY);
    this.fallSpeed = travel / durationSeconds;
    this.onDropMove({ x: this.dropX, y: this.dropY });
  }

  public setIdleMode(fillRatio?: number): void {
    this.isPlaying = false;
    this.pointerDown = false;
    this.isDraggingToCatch = false;
    this.bladeTrail = [];
    this.onDropMove(null);
    if (typeof fillRatio === "number") {
      this.setFillRatio(fillRatio);
    }
  }

  public handlePointerDown(x: number, y: number): void {
    if (!this.isPlaying || this.isPaused) return;
    this.pointerDown = true;
    this.isDraggingToCatch = false;
    this.startX = x;
    this.startY = y;
    this.lastX = x;
    this.lastY = y;
    this.velX = 0;
    this.velY = 0;
    this.lastMoveTs = performance.now();
    this.bladeTrail.push({ x, y, age: 0 });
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

    // 1) Drag downward toward fixed crystal glass -> lock droplet and pull into glass
    if (
      !this.isDraggingToCatch &&
      totalY > 20 &&
      totalY > Math.abs(totalX) * 1.15
    ) {
      const distFromDrop = Math.hypot(this.startX - this.dropX, this.startY - this.dropY);
      if (distFromDrop < 135 || totalY > 34) {
        this.isDraggingToCatch = true;
        this.bladeTrail = [];
      }
    }

    if (this.isDraggingToCatch) {
      this.dropX = Math.max(
        this.width * 0.24,
        Math.min(this.width * 0.76, this.dropX + stepX * 0.35)
      );
      this.dropY = Math.max(
        this.spawnY * 0.8,
        Math.min(this.glassTopY + 12, this.dropY + Math.max(0, stepY * 1.15))
      );
      this.onDropMove({ x: this.dropX, y: this.dropY });

      if (this.dropY >= this.glassTopY - 10) {
        this.triggerCatch();
      }
      return;
    }

    // 2) Fruit-Ninja glowing blade trail & segment-circle collision!
    this.bladeTrail.push({ x, y, age: 0 });
    if (this.bladeTrail.length > 26) {
      this.bladeTrail.shift();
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
      (stepDist > 7 || Math.abs(totalX) > 38) &&
      Math.abs(totalX) >= Math.abs(totalY) * 0.55
    ) {
      this.triggerSliceBurst(stepX >= 0 ? 1 : -1);
    }
  }

  public handlePointerUp(): void {
    if (!this.isPlaying || this.isPaused) {
      this.pointerDown = false;
      this.isDraggingToCatch = false;
      return;
    }
    const totalX = this.lastX - this.startX;
    const totalY = this.lastY - this.startY;
    const wasDragging = this.isDraggingToCatch;
    this.pointerDown = false;
    this.isDraggingToCatch = false;

    if (
      (wasDragging && totalY >= 58) ||
      (this.velY > 440 && this.velY > Math.abs(this.velX) * 1.1)
    ) {
      this.triggerCatch();
      return;
    }

    if (Math.abs(totalX) >= 76 && Math.abs(totalX) > Math.abs(totalY) * 1.15) {
      this.triggerSliceBurst(totalX >= 0 ? 1 : -1);
    }
  }

  private triggerCatch(): void {
    if (!this.isPlaying) return;
    this.isPlaying = false;
    this.pointerDown = false;
    this.isDraggingToCatch = false;
    this.onDropMove(null);
    this.waveImpulse = 1.0;
    this.spawnWaterSplash(this.glassCenterX, this.glassTopY + 14);
    this.onRoundResolved("caught");
  }

  private triggerSliceBurst(dirX: number): void {
    if (!this.isPlaying) return;
    this.isPlaying = false;
    this.pointerDown = false;
    this.isDraggingToCatch = false;
    const cx = this.dropX;
    const cy = this.dropY;
    this.onDropMove(null);

    this.dropHalves = [
      {
        x: cx - 10,
        y: cy,
        vx: -140 - dirX * 35,
        vy: -130,
        angle: -0.25,
        vAngle: -4.2,
        life: 0.72,
        isLeft: true,
      },
      {
        x: cx + 10,
        y: cy,
        vx: 140 + dirX * 35,
        vy: -115,
        angle: 0.25,
        vAngle: 4.2,
        life: 0.72,
        isLeft: false,
      },
    ];
    this.spawnSliceStarburst(cx, cy);
    this.onRoundResolved("burst");
  }

  private triggerMissedAtGlass(): void {
    if (!this.isPlaying) return;
    this.isPlaying = false;
    this.pointerDown = false;
    this.isDraggingToCatch = false;
    this.onDropMove(null);
    this.glassMissFlash = 1.0;
    this.waveImpulse = 0.55;
    this.spawnMissSplash(this.glassCenterX, this.glassTopY + 10);
    this.onRoundResolved("missed");
  }

  private spawnWaterSplash(x: number, y: number): void {
    const colors = ["#E0F9FF", "#67E8F9", "#38BDF8", "#34D399"];
    for (let i = 0; i < 24; i += 1) {
      const spread = (Math.random() - 0.5) * 2.1;
      const speed = 150 + Math.random() * 210;
      this.particles.push({
        x: x + (Math.random() - 0.5) * 32,
        y,
        vx: Math.sin(spread) * speed,
        vy: -Math.abs(Math.cos(spread * 0.6)) * speed - 60,
        radius: 2.6 + Math.random() * 3.8,
        color: colors[i % colors.length],
        life: 0.72 + Math.random() * 0.25,
        maxLife: 0.95,
        gravity: 560,
      });
    }
  }

  private spawnSliceStarburst(x: number, y: number): void {
    const colors = ["#F472B6", "#C084FC", "#FDE68A", "#67E8F9", "#FFFFFF"];
    for (let i = 0; i < 30; i += 1) {
      const angle = (i / 30) * Math.PI * 2 + Math.random() * 0.2;
      const speed = 120 + Math.random() * 260;
      this.particles.push({
        x,
        y,
        vx: Math.cos(angle) * speed,
        vy: Math.sin(angle) * speed,
        radius: 2.2 + Math.random() * 3.8,
        color: colors[i % colors.length],
        life: 0.55 + Math.random() * 0.3,
        maxLife: 0.85,
        gravity: 160,
      });
    }
  }

  private spawnMissSplash(x: number, y: number): void {
    const colors = ["#FB7185", "#FDA4AF", "#F97316"];
    for (let i = 0; i < 14; i += 1) {
      const spread = (Math.random() - 0.5) * 2.0;
      const speed = 90 + Math.random() * 140;
      this.particles.push({
        x: x + (Math.random() - 0.5) * 26,
        y,
        vx: Math.sin(spread) * speed,
        vy: -Math.abs(Math.cos(spread * 0.5)) * speed - 30,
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
    const targetGlow = this.isDraggingToCatch ? 1 : 0;
    this.glassCatchGlow += (targetGlow - this.glassCatchGlow) * Math.min(1, dt * 8);

    for (let i = this.bladeTrail.length - 1; i >= 0; i -= 1) {
      this.bladeTrail[i].age += dt;
      if (this.bladeTrail[i].age > 0.19) {
        this.bladeTrail.splice(i, 1);
      }
    }

    if (this.isPlaying && !this.isPaused && !this.isDraggingToCatch) {
      this.dropY += this.fallSpeed * dt;
      this.onDropMove({ x: this.dropX, y: this.dropY });

      if (this.dropY >= this.glassTopY - 4) {
        this.triggerMissedAtGlass();
      }
    }

    for (let i = this.dropHalves.length - 1; i >= 0; i -= 1) {
      const h = this.dropHalves[i];
      h.x += h.vx * dt;
      h.y += h.vy * dt;
      h.vy += 640 * dt;
      h.angle += h.vAngle * dt;
      h.life -= dt;
      if (h.life <= 0) this.dropHalves.splice(i, 1);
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

    // 1. Ambient rising bokeh ocean bubbles
    for (const b of BUBBLE_SEEDS) {
      const t = (this.time * b.speed + b.phase) % 1;
      const y = this.height * (1.04 - t * 1.08);
      const drift = Math.sin(t * Math.PI * 2 + b.phase * 8) * 6;
      const x = this.width * b.nx + drift;
      const alpha = Math.max(0, Math.sin(t * Math.PI)) * 0.3;
      ctx.fillStyle = `rgba(125, 211, 252, ${alpha.toFixed(3)})`;
      ctx.beginPath();
      ctx.arc(x, y, b.r, 0, Math.PI * 2);
      ctx.fill();
    }

    // 2. Permanently fixed bottom Crystal Tumbler Glass
    this.renderFixedGlass(ctx);

    // 3. Active falling droplet (+ emerald tractor-beam when dragging down to catch)
    if (this.isPlaying) {
      if (this.isDraggingToCatch) {
        const beamGrad = ctx.createLinearGradient(
          this.dropX,
          this.dropY,
          this.glassCenterX,
          this.glassTopY
        );
        beamGrad.addColorStop(0, "rgba(52, 211, 153, 0.5)");
        beamGrad.addColorStop(1, "rgba(16, 185, 129, 0.05)");
        ctx.strokeStyle = beamGrad;
        ctx.lineWidth = 2.6;
        ctx.lineCap = "round";
        ctx.beginPath();
        ctx.moveTo(this.dropX, this.dropY + this.dropRadius * 0.6);
        ctx.lineTo(this.glassCenterX, this.glassTopY + 4);
        ctx.stroke();
      }
      this.renderFallingDroplet(ctx, this.dropX, this.dropY, this.dropRadius);
    }

    // 4. Split droplet halves flying apart with spin
    for (const h of this.dropHalves) {
      const alpha = Math.max(0, Math.min(1, h.life / 0.72));
      ctx.save();
      ctx.translate(h.x, h.y);
      ctx.rotate(h.angle);
      const r = this.dropRadius * 0.85;
      ctx.beginPath();
      if (h.isLeft) {
        ctx.rect(-r * 1.3, -r * 1.5, r * 1.3, r * 3.0);
      } else {
        ctx.rect(0, -r * 1.5, r * 1.3, r * 3.0);
      }
      ctx.clip();
      this.traceTeardrop(ctx, 0, 0, r);
      ctx.fillStyle = `rgba(56, 189, 248, ${(0.85 * alpha).toFixed(3)})`;
      ctx.fill();
      ctx.strokeStyle = `rgba(244, 114, 182, ${(0.9 * alpha).toFixed(3)})`;
      ctx.lineWidth = 1.8;
      ctx.stroke();
      ctx.restore();
    }

    // 5. Splash & starburst particles
    for (const p of this.particles) {
      const alpha = Math.max(0, Math.min(1, p.life / p.maxLife));
      ctx.globalAlpha = alpha;
      ctx.fillStyle = p.color;
      ctx.beginPath();
      ctx.arc(p.x, p.y, p.radius * (0.4 + alpha * 0.6), 0, Math.PI * 2);
      ctx.fill();
    }
    ctx.globalAlpha = 1;

    // 6. Fruit-Ninja glowing katana blade trail
    if (this.bladeTrail.length >= 2) {
      ctx.lineCap = "round";
      for (let i = 1; i < this.bladeTrail.length; i += 1) {
        const prev = this.bladeTrail[i - 1];
        const curr = this.bladeTrail[i];
        const progress = i / this.bladeTrail.length;
        const fade = Math.max(0, 1 - curr.age / 0.19);
        const w = progress * 10 * fade;
        if (w <= 0.4) continue;

        ctx.save();
        ctx.shadowColor = "rgba(244, 114, 182, 0.9)";
        ctx.shadowBlur = 12;
        ctx.strokeStyle = `rgba(244, 114, 182, ${(0.55 * fade).toFixed(3)})`;
        ctx.lineWidth = w * 2.0;
        ctx.beginPath();
        ctx.moveTo(prev.x, prev.y);
        ctx.lineTo(curr.x, curr.y);
        ctx.stroke();

        ctx.shadowBlur = 0;
        ctx.strokeStyle = `rgba(255, 255, 255, ${(0.95 * fade).toFixed(3)})`;
        ctx.lineWidth = w * 0.72;
        ctx.beginPath();
        ctx.moveTo(prev.x, prev.y);
        ctx.lineTo(curr.x, curr.y);
        ctx.stroke();
        ctx.restore();
      }
    }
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

    // Soft radiant glow under fixed glass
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
      glowGrad.addColorStop(0, `rgba(251, 113, 133, ${(0.42 * this.glassMissFlash).toFixed(3)})`);
    } else if (this.glassCatchGlow > 0.1) {
      glowGrad.addColorStop(0, "rgba(52, 211, 153, 0.38)");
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

    // Clipped animated cyan liquid inside fixed glass
    ctx.save();
    traceGlass();
    ctx.clip();

    const backing = ctx.createLinearGradient(this.glassCenterX, topY, this.glassCenterX, bottomY);
    backing.addColorStop(0, "rgba(255,255,255,0.08)");
    backing.addColorStop(1, "rgba(14,165,233,0.12)");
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
        Math.sin(t * Math.PI * 2.2 + this.time * 3.2) * waveAmp +
        Math.cos(t * Math.PI * 3.4 - this.time * 2.6) * (waveAmp * 0.35);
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

    // Surface meniscus shimmer
    ctx.beginPath();
    for (let i = 0; i <= steps; i += 1) {
      const t = i / steps;
      const px = left + w * t;
      const py = surfaceY + Math.sin(t * Math.PI * 2.2 + this.time * 3.2) * waveAmp;
      if (i === 0) ctx.moveTo(px, py);
      else ctx.lineTo(px, py);
    }
    ctx.strokeStyle = "rgba(224, 249, 255, 0.92)";
    ctx.lineWidth = 2.4;
    ctx.stroke();

    // Micro bubbles inside liquid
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

    // Outer glass rim & specular reflections
    const rimStroke =
      this.glassMissFlash > 0.1
        ? `rgba(251, 113, 133, ${(0.55 + this.glassMissFlash * 0.4).toFixed(3)})`
        : this.glassCatchGlow > 0.05
        ? `rgba(52, 211, 153, ${(0.55 + this.glassCatchGlow * 0.45).toFixed(3)})`
        : "rgba(255, 255, 255, 0.45)";

    traceGlass();
    ctx.strokeStyle = rimStroke;
    ctx.lineWidth = 1.7 + this.glassCatchGlow * 1.1;
    ctx.stroke();

    // Top oval opening rim
    ctx.beginPath();
    ctx.ellipse(this.glassCenterX, topY + 1, (rightTop - leftTop) / 2, 5.5, 0, 0, Math.PI * 2);
    ctx.strokeStyle = rimStroke;
    ctx.lineWidth = 1.5 + this.glassCatchGlow * 1.1;
    ctx.stroke();

    // Specular side highlights
    ctx.strokeStyle = "rgba(255,255,255,0.28)";
    ctx.lineWidth = 3.0;
    ctx.lineCap = "round";
    ctx.beginPath();
    ctx.moveTo(leftTop + w * 0.07, topY + h * 0.11);
    ctx.lineTo(leftBottom + w * 0.05, bottomY - h * 0.16);
    ctx.stroke();

    ctx.strokeStyle = "rgba(255,255,255,0.16)";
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
    ctx.shadowColor = this.isDraggingToCatch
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
    if (this.isDraggingToCatch) {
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

    // Glossy specular highlight
    ctx.translate(cx - r * 0.28, cy + r * 0.12);
    ctx.rotate(-0.3);
    ctx.fillStyle = "rgba(255, 255, 255, 0.72)";
    ctx.beginPath();
    ctx.ellipse(0, 0, r * 0.16, r * 0.31, 0, 0, Math.PI * 2);
    ctx.fill();
    ctx.restore();
  }
}
