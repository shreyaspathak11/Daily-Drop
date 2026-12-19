import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flame/game.dart';
import 'package:flutter/material.dart';

import 'package:daily_drop/domain/entities/preferences_entity.dart';

enum DropActionOutcome { caught, burst, missed }

class _RippleTrailPoint {
  _RippleTrailPoint(this.pos, this.age);

  final Offset pos;
  double age;
}

class _BubbleSeed {
  _BubbleSeed(this.nx, this.radius, this.phase, this.speed);

  final double nx;
  final double radius;
  final double phase;
  final double speed;
}

class _HydroParticle {
  _HydroParticle({
    required this.x,
    required this.y,
    required this.vx,
    required this.vy,
    required this.radius,
    required this.color,
    required this.life,
    required this.maxLife,
    this.gravity = 520,
  });

  double x;
  double y;
  double vx;
  double vy;
  double radius;
  Color color;
  double life;
  double maxLife;
  double gravity;
}

class _ShockwaveRing {
  _ShockwaveRing({
    required this.x,
    required this.y,
    required this.maxRadius,
    required this.color,
    required this.maxLife,
  }) : life = maxLife;

  final double x;
  final double y;
  final double maxRadius;
  final Color color;
  final double maxLife;
  double life;
}

/// Daily Drop's signature 60fps Flutter Flame arcade physics engine:
/// - Permanently fixed Crystal Drop Vessel anchored at bottom center.
/// - Progressive-speed gravity-falling glossy 3D news droplet with hydro wake.
/// - Aqua-Mist swipe arc with segment-circle hit detection that pops fake drops
///   into concentric hydro-shockwave rings + radial water-mist droplets.
/// - Emerald hydro-stream pull-down catch into the fixed crystal glass + crown splash.
/// - Subtle camera impact shake & danger-zone rim pulse for authentic arcade feel.
class CatchTheDropFlameGame extends FlameGame {
  CatchTheDropFlameGame({
    required this.onRoundResolved,
    this.onDropGrab,
  });

  final void Function(DropActionOutcome outcome) onRoundResolved;
  final VoidCallback? onDropGrab;

  /// Exposed position of the active droplet so the frosted headline pill glides smoothly above it.
  final ValueNotifier<Offset?> dropPositionNotifier = ValueNotifier<Offset?>(null);

  // Ambient, vessel & camera impact state
  bool _isLight = false;
  double _time = 0;
  double _targetFill = 0.28;
  double _currentFill = 0.28;
  bool _fullGlassOverflow = false;
  double _overflowTimer = 0;
  double _waveImpulse = 0;
  double _glassCatchGlow = 0;
  double _glassMissFlash = 0;
  double _shakeIntensity = 0;

  // Active drop physics (base velocity + subtle gravity acceleration)
  bool _isPlaying = false;
  bool _isPaused = false;
  bool _pendingSpawn = false;
  double _pendingSpawnDuration = 5.6;
  double _dropX = 0;
  double _dropY = 0;
  double _dropVy = 72;
  double _dropGravity = 16;
  final double _dropRadius = 33;

  // Pointer & Daily Drop hydro-ripple swipe state
  bool _pointerDown = false;
  bool _isPullingToGlass = false;
  Offset _pointerStart = Offset.zero;
  Offset _lastPointer = Offset.zero;
  final List<_RippleTrailPoint> _rippleTrail = [];

  // Particle & expanding hydro-shockwave pools
  final List<_HydroParticle> _particles = [];
  final List<_ShockwaveRing> _rings = [];
  final math.Random _rng = math.Random();

  static final List<_BubbleSeed> _bubbles = [
    _BubbleSeed(0.06, 3.0, 0.05, 0.12),
    _BubbleSeed(0.16, 4.4, 0.38, 0.09),
    _BubbleSeed(0.26, 2.2, 0.72, 0.14),
    _BubbleSeed(0.39, 3.8, 0.19, 0.10),
    _BubbleSeed(0.53, 2.6, 0.61, 0.13),
    _BubbleSeed(0.66, 4.8, 0.84, 0.08),
    _BubbleSeed(0.77, 3.2, 0.27, 0.11),
    _BubbleSeed(0.88, 2.4, 0.51, 0.14),
    _BubbleSeed(0.12, 2.0, 0.91, 0.10),
    _BubbleSeed(0.60, 2.9, 0.12, 0.12),
    _BubbleSeed(0.83, 4.1, 0.66, 0.09),
    _BubbleSeed(0.32, 3.3, 0.44, 0.11),
    _BubbleSeed(0.93, 2.8, 0.21, 0.12),
  ];

  // Fixed crystal glass geometry anchored permanently at bottom center
  double get _glassWidth => (size.x * 0.48).clamp(160.0, 210.0);
  double get _glassHeight => (size.y * 0.19).clamp(108.0, 138.0);
  double get _glassBottomY => size.y - 28.0;
  double get _glassTopY => _glassBottomY - _glassHeight;
  double get _glassCenterX => size.x * 0.5;
  double get _spawnY => (size.y * 0.23).clamp(138.0, 185.0);

  @override
  Color backgroundColor() => const Color(0x00000000);

  void setFillRatio(double ratio) {
    final next = ratio.clamp(0.18, 0.96);
    if (next > _targetFill + 0.02) {
      _waveImpulse = math.max(_waveImpulse, 0.85);
    }
    _targetFill = next;
  }

  void setFullGlassOverflow(bool enabled) {
    _fullGlassOverflow = enabled;
    if (enabled) {
      _targetFill = 0.96;
      _waveImpulse = 1.0;
    }
  }

  void setThemeMode(AppThemeMode mode) {
    _isLight = mode == AppThemeMode.light;
  }

  void setPaused(bool paused) {
    _isPaused = paused;
  }

  @override
  void onGameResize(Vector2 size) {
    super.onGameResize(size);
    if (_pendingSpawn && size.x > 0 && size.y > 0) {
      _pendingSpawn = false;
      spawnDrop(durationSeconds: _pendingSpawnDuration);
    }
  }

  /// Spawns a fresh falling droplet with brisk, authentic arcade gravity momentum.
  void spawnDrop({double durationSeconds = 5.6}) {
    if (size.x <= 0 || size.y <= 0) {
      _pendingSpawn = true;
      _pendingSpawnDuration = durationSeconds;
      return;
    }
    _pendingSpawn = false;
    _isPlaying = true;
    _pointerDown = false;
    _isPullingToGlass = false;
    _rippleTrail.clear();
    _dropX = size.x * 0.5;
    _dropY = _spawnY;

    // Solve y(T) = v0*T + 0.5*g*T^2 = travelDist for natural arcade acceleration
    final travelDist = math.max(150.0, (_glassTopY - 6) - _spawnY);
    final t = durationSeconds.clamp(4.2, 7.0);
    _dropGravity = (travelDist * 0.34) / (0.5 * t * t);
    _dropVy = (travelDist * 0.66) / t;
    dropPositionNotifier.value = Offset(_dropX, _dropY);
  }

  void setIdleMode({double? fillRatio}) {
    _isPlaying = false;
    _pointerDown = false;
    _isPullingToGlass = false;
    _rippleTrail.clear();
    dropPositionNotifier.value = null;
    if (fillRatio != null) {
      _targetFill = fillRatio.clamp(0.18, 0.92);
    }
  }

  // ==================== DAILY DROP GESTURE HANDLERS ====================

  void handlePointerDown(Offset localPos) {
    if (!_isPlaying || _isPaused) return;
    _pointerDown = true;
    _pointerStart = localPos;
    _lastPointer = localPos;
    _isPullingToGlass = false;
    _rippleTrail.add(_RippleTrailPoint(localPos, 0));
  }

  void handlePointerMove(Offset localPos) {
    if (!_isPlaying || _isPaused || !_pointerDown) return;

    final prev = _lastPointer;
    final totalDelta = localPos - _pointerStart;
    final stepDelta = localPos - prev;
    _lastPointer = localPos;

    // 1) Pull downward -> grab drop onto glowing emerald hydro-stream into the fixed glass
    if (!_isPullingToGlass &&
        totalDelta.dy > 18 &&
        totalDelta.dy > totalDelta.dx.abs() * 1.12) {
      final nearDropOrDownPull =
          (Offset(_dropX, _dropY) - _pointerStart).distance < 145 ||
              totalDelta.dy > 32;
      if (nearDropOrDownPull) {
        _isPullingToGlass = true;
        _rippleTrail.clear();
        onDropGrab?.call();
      }
    }

    if (_isPullingToGlass) {
      _dropX = (_dropX + stepDelta.dx * 0.35).clamp(
        size.x * 0.22,
        size.x * 0.78,
      );
      _dropY = (_dropY + math.max(0, stepDelta.dy * 1.2)).clamp(
        _spawnY * 0.8,
        _glassTopY + 12,
      );
      dropPositionNotifier.value = Offset(_dropX, _dropY);

      if (_dropY >= _glassTopY - 12) {
        _triggerCatch();
      }
      return;
    }

    // 2) Swipe across drop -> Aqua-Mist ripple ribbon & pop burst on collision
    _rippleTrail.add(_RippleTrailPoint(localPos, 0));
    if (_rippleTrail.length > 22) {
      _rippleTrail.removeAt(0);
    }

    final hitDrop = _segmentIntersectsCircle(
      prev,
      localPos,
      Offset(_dropX, _dropY),
      _dropRadius + 24,
    );
    final fastEnough = stepDelta.distance > 6.5 || totalDelta.dx.abs() > 36;
    if (hitDrop && fastEnough && totalDelta.dx.abs() >= totalDelta.dy.abs() * 0.55) {
      _triggerPopBurst();
    }
  }

  void handlePointerUp(Offset velocity) {
    if (!_isPlaying || _isPaused) {
      _pointerDown = false;
      _isPullingToGlass = false;
      return;
    }
    final totalDelta = _lastPointer - _pointerStart;
    final wasPulling = _isPullingToGlass;
    _pointerDown = false;
    _isPullingToGlass = false;

    if ((wasPulling && totalDelta.dy >= 56) ||
        (velocity.dy > 420 && velocity.dy > velocity.dx.abs() * 1.1)) {
      _triggerCatch();
      return;
    }

    if (totalDelta.dx.abs() >= 72 &&
        totalDelta.dx.abs() > totalDelta.dy.abs() * 1.15) {
      _triggerPopBurst();
    }
  }

  void _triggerCatch() {
    if (!_isPlaying) return;
    _isPlaying = false;
    _pointerDown = false;
    _isPullingToGlass = false;
    dropPositionNotifier.value = null;

    _waveImpulse = 1.0;
    _shakeIntensity = 3.2;
    _rings.add(
      _ShockwaveRing(
        x: _glassCenterX,
        y: _glassTopY + 6,
        maxRadius: _glassWidth * 0.52,
        color: const Color(0xFF34D399),
        maxLife: 0.48,
      ),
    );
    _spawnWaterSplash(_glassCenterX, _glassTopY + 12);
    onRoundResolved(DropActionOutcome.caught);
  }

  void _triggerPopBurst() {
    if (!_isPlaying) return;
    _isPlaying = false;
    _pointerDown = false;
    _isPullingToGlass = false;
    final cx = _dropX;
    final cy = _dropY;
    dropPositionNotifier.value = null;

    _shakeIntensity = 4.6;
    // Signature Daily Drop concentric hydro-shockwave rings + aqua-coral water mist
    _rings.addAll([
      _ShockwaveRing(
        x: cx,
        y: cy,
        maxRadius: 96,
        color: const Color(0xFF67E8F9),
        maxLife: 0.44,
      ),
      _ShockwaveRing(
        x: cx,
        y: cy,
        maxRadius: 132,
        color: const Color(0xFFF472B6),
        maxLife: 0.56,
      ),
    ]);
    _spawnPopMistBurst(cx, cy);
    onRoundResolved(DropActionOutcome.burst);
  }

  void _triggerMissedAtGlass() {
    if (!_isPlaying) return;
    _isPlaying = false;
    _pointerDown = false;
    _isPullingToGlass = false;
    dropPositionNotifier.value = null;

    _glassMissFlash = 1.0;
    _waveImpulse = 0.6;
    _shakeIntensity = 5.2;
    _rings.add(
      _ShockwaveRing(
        x: _glassCenterX,
        y: _glassTopY + 4,
        maxRadius: _glassWidth * 0.56,
        color: const Color(0xFFFB7185),
        maxLife: 0.45,
      ),
    );
    _spawnMissSplash(_glassCenterX, _glassTopY + 10);
    onRoundResolved(DropActionOutcome.missed);
  }

  void _spawnWaterSplash(double x, double y) {
    const colors = [
      Color(0xFFE0F9FF),
      Color(0xFF67E8F9),
      Color(0xFF38BDF8),
      Color(0xFF34D399),
    ];
    for (var i = 0; i < 28; i++) {
      final spread = (_rng.nextDouble() - 0.5) * 2.1;
      final speed = 165 + _rng.nextDouble() * 220;
      _particles.add(
        _HydroParticle(
          x: x + (_rng.nextDouble() - 0.5) * 34,
          y: y,
          vx: math.sin(spread) * speed,
          vy: -math.cos(spread * 0.6).abs() * speed - 68,
          radius: 2.6 + _rng.nextDouble() * 3.8,
          color: colors[i % colors.length],
          life: 0.70 + _rng.nextDouble() * 0.25,
          maxLife: 0.95,
          gravity: 580,
        ),
      );
    }
  }

  void _spawnPopMistBurst(double x, double y) {
    const colors = [
      Color(0xFFE0F9FF),
      Color(0xFF67E8F9),
      Color(0xFF38BDF8),
      Color(0xFFF472B6),
      Color(0xFFC084FC),
    ];
    for (var i = 0; i < 36; i++) {
      final angle = (i / 36) * math.pi * 2 + _rng.nextDouble() * 0.18;
      final speed = 110 + _rng.nextDouble() * 270;
      _particles.add(
        _HydroParticle(
          x: x,
          y: y,
          vx: math.cos(angle) * speed,
          vy: math.sin(angle) * speed,
          radius: 2.2 + _rng.nextDouble() * 4.2,
          color: colors[i % colors.length],
          life: 0.52 + _rng.nextDouble() * 0.30,
          maxLife: 0.82,
          gravity: 210,
        ),
      );
    }
  }

  void _spawnMissSplash(double x, double y) {
    const colors = [Color(0xFFFB7185), Color(0xFFFDA4AF), Color(0xFFF97316)];
    for (var i = 0; i < 16; i++) {
      final spread = (_rng.nextDouble() - 0.5) * 2.0;
      final speed = 95 + _rng.nextDouble() * 145;
      _particles.add(
        _HydroParticle(
          x: x + (_rng.nextDouble() - 0.5) * 28,
          y: y,
          vx: math.sin(spread) * speed,
          vy: -math.cos(spread * 0.5).abs() * speed - 35,
          radius: 2.4 + _rng.nextDouble() * 2.6,
          color: colors[i % colors.length],
          life: 0.55,
          maxLife: 0.55,
          gravity: 480,
        ),
      );
    }
  }

  bool _segmentIntersectsCircle(
    Offset p1,
    Offset p2,
    Offset center,
    double radius,
  ) {
    final dx = p2.dx - p1.dx;
    final dy = p2.dy - p1.dy;
    final lenSq = dx * dx + dy * dy;
    if (lenSq < 0.0001) {
      return (p1 - center).distance <= radius;
    }
    final t = (((center.dx - p1.dx) * dx + (center.dy - p1.dy) * dy) / lenSq)
        .clamp(0.0, 1.0);
    final closest = Offset(p1.dx + t * dx, p1.dy + t * dy);
    return (closest - center).distance <= radius;
  }

  // ==================== 60FPS PHYSICS LOOP ====================

  @override
  void update(double dt) {
    super.update(dt);
    final safeDt = dt.clamp(0.0, 0.05);
    _time += safeDt;

    _currentFill += (_targetFill - _currentFill) * math.min(1.0, safeDt * 4.5);
    _waveImpulse = math.max(0.0, _waveImpulse - safeDt * 1.45);
    _glassMissFlash = math.max(0.0, _glassMissFlash - safeDt * 1.8);
    _shakeIntensity = math.max(0.0, _shakeIntensity - safeDt * 26.0);
    final targetGlow = _isPullingToGlass ? 1.0 : 0.0;
    _glassCatchGlow += (targetGlow - _glassCatchGlow) * math.min(1.0, safeDt * 8.0);

    for (var i = _rippleTrail.length - 1; i >= 0; i--) {
      _rippleTrail[i].age += safeDt;
      if (_rippleTrail[i].age > 0.22) {
        _rippleTrail.removeAt(i);
      }
    }

    // Automatic gravity-accelerated drop fall
    if (_isPlaying && !_isPaused && !_isPullingToGlass) {
      _dropVy += _dropGravity * safeDt;
      _dropY += _dropVy * safeDt;
      dropPositionNotifier.value = Offset(_dropX, _dropY);

      if (_dropY >= _glassTopY - 4) {
        _triggerMissedAtGlass();
      }
    }

    if (_fullGlassOverflow) {
      _overflowTimer += safeDt;
      if (_overflowTimer >= 0.14) {
        _overflowTimer = 0;
        const sparkleColors = [
          Color(0xFFFDE68A),
          Color(0xFF67E8F9),
          Color(0xFF38BDF8),
          Color(0xFF34D399),
        ];
        final rimLeft = _glassCenterX - _glassWidth * 0.42;
        final px = rimLeft + _rng.nextDouble() * (_glassWidth * 0.84);
        _particles.add(
          _HydroParticle(
            x: px,
            y: _glassTopY + 4,
            vx: (_rng.nextDouble() - 0.5) * 72,
            vy: -65 - _rng.nextDouble() * 80,
            radius: 2.0 + _rng.nextDouble() * 2.4,
            color: sparkleColors[_rng.nextInt(sparkleColors.length)],
            life: 0.72 + _rng.nextDouble() * 0.35,
            maxLife: 1.05,
            gravity: 165,
          ),
        );
      }
    }

    for (var i = _rings.length - 1; i >= 0; i--) {
      _rings[i].life -= safeDt;
      if (_rings[i].life <= 0) _rings.removeAt(i);
    }

    for (var i = _particles.length - 1; i >= 0; i--) {
      final p = _particles[i];
      p.x += p.vx * safeDt;
      p.y += p.vy * safeDt;
      p.vy += p.gravity * safeDt;
      p.life -= safeDt;
      if (p.life <= 0) _particles.removeAt(i);
    }
  }

  // ==================== 60FPS RENDERING ====================

  @override
  void render(Canvas canvas) {
    super.render(canvas);
    if (size.x <= 0 || size.y <= 0) return;

    canvas.save();
    if (_shakeIntensity > 0.1) {
      final sx = (_rng.nextDouble() - 0.5) * 2 * _shakeIntensity;
      final sy = (_rng.nextDouble() - 0.5) * 2 * _shakeIntensity;
      canvas.translate(sx, sy);
    }

    _renderOceanBubbles(canvas);
    _renderFixedCrystalGlass(canvas);

    if (_isPlaying) {
      if (_isPullingToGlass) {
        _renderHydroPullStream(canvas);
      } else {
        _renderDropSlipstream(canvas);
      }
      _renderFallingDroplet(canvas, _dropX, _dropY, _dropRadius);
    }

    _renderShockwaveRings(canvas);
    _renderParticles(canvas);
    _renderHydroWaveTrail(canvas);
    canvas.restore();
  }

  void _renderOceanBubbles(Canvas canvas) {
    final paint = Paint()..style = PaintingStyle.fill;
    final bubbleBase = _isLight ? const Color(0xFF0284C7) : const Color(0xFF7DD3FC);
    final alphaFactor = _isLight ? 0.22 : 0.30;
    for (final b in _bubbles) {
      final t = (_time * b.speed + b.phase) % 1.0;
      final y = size.y * (1.04 - t * 1.08);
      final drift = math.sin(t * math.pi * 2 + b.phase * 8) * 6.0;
      final x = size.x * b.nx + drift;
      final alpha = math.sin(t * math.pi).clamp(0.0, 1.0) * alphaFactor;
      paint.color = bubbleBase.withValues(alpha: alpha);
      canvas.drawCircle(Offset(x, y), b.radius, paint);
    }
  }

  void _renderDropSlipstream(Canvas canvas) {
    final wakePaint = Paint()
      ..shader = ui.Gradient.linear(
        Offset(_dropX, _dropY - _dropRadius * 2.4),
        Offset(_dropX, _dropY - _dropRadius * 0.9),
        [
          const Color(0xFF38BDF8).withValues(alpha: 0.0),
          const Color(0xFF67E8F9).withValues(alpha: 0.32),
        ],
      )
      ..strokeWidth = 2.0
      ..strokeCap = StrokeCap.round;

    canvas.drawLine(
      Offset(_dropX - 11, _dropY - _dropRadius * 2.1),
      Offset(_dropX - 9, _dropY - _dropRadius * 1.05),
      wakePaint,
    );
    canvas.drawLine(
      Offset(_dropX + 11, _dropY - _dropRadius * 2.1),
      Offset(_dropX + 9, _dropY - _dropRadius * 1.05),
      wakePaint,
    );
  }

  void _renderHydroPullStream(Canvas canvas) {
    final streamPaint = Paint()
      ..shader = ui.Gradient.linear(
        Offset(_dropX, _dropY),
        Offset(_glassCenterX, _glassTopY),
        [
          const Color(0xFF34D399).withValues(alpha: 0.55),
          const Color(0xFF10B981).withValues(alpha: 0.08),
        ],
      )
      ..strokeWidth = 3.2
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(
      Offset(_dropX, _dropY + _dropRadius * 0.6),
      Offset(_glassCenterX, _glassTopY + 4),
      streamPaint,
    );
  }

  void _renderFixedCrystalGlass(Canvas canvas) {
    final w = _glassWidth;
    final h = _glassHeight;
    final left = _glassCenterX - w * 0.5;
    final topY = _glassTopY;
    final bottomY = _glassBottomY;

    final leftTop = left + w * 0.06;
    final rightTop = left + w * 0.94;
    final leftBottom = left + w * 0.17;
    final rightBottom = left + w * 0.83;

    // Danger-zone pulse when untouched falling drop approaches the glass rim
    double urgency = 0.0;
    if (_isPlaying && !_isPullingToGlass) {
      final totalSpan = math.max(1.0, _glassTopY - _spawnY);
      final progress = ((_dropY - _spawnY) / totalSpan).clamp(0.0, 1.0);
      if (progress > 0.72) {
        urgency = ((progress - 0.72) / 0.28) *
            (0.65 + 0.35 * math.sin(_time * 16).abs());
      }
    }

    final glowColor = _glassMissFlash > 0.1
        ? const Color(0xFFFB7185).withValues(alpha: 0.42 * _glassMissFlash)
        : _fullGlassOverflow
            ? const Color(0xFFFACC15).withValues(alpha: 0.42)
            : _glassCatchGlow > 0.1
            ? const Color(0xFF34D399).withValues(alpha: 0.38)
            : urgency > 0.05
                ? const Color(0xFFFB923C).withValues(alpha: 0.36 * urgency)
                : const Color(0xFF22D3EE).withValues(alpha: 0.25);

    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(_glassCenterX, bottomY - h * 0.1),
        width: w * 0.96,
        height: h * 0.46,
      ),
      Paint()
        ..color = glowColor
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 22),
    );

    final glassPath = Path()
      ..moveTo(leftTop, topY)
      ..lineTo(leftBottom, bottomY - h * 0.12)
      ..quadraticBezierTo(leftBottom, bottomY, leftBottom + w * 0.14, bottomY)
      ..lineTo(rightBottom - w * 0.14, bottomY)
      ..quadraticBezierTo(rightBottom, bottomY, rightBottom, bottomY - h * 0.12)
      ..lineTo(rightTop, topY)
      ..close();

    canvas.save();
    canvas.clipPath(glassPath);

    canvas.drawPath(
      glassPath,
      Paint()
        ..shader = ui.Gradient.linear(
          Offset(_glassCenterX, topY),
          Offset(_glassCenterX, bottomY),
          _isLight
              ? [
                  Colors.white.withValues(alpha: 0.65),
                  const Color(0xFF0EA5E9).withValues(alpha: 0.16),
                ]
              : [
                  Colors.white.withValues(alpha: 0.08),
                  const Color(0xFF0EA5E9).withValues(alpha: 0.11),
                ],
        ),
    );

    final usableH = (bottomY - topY) * 0.86;
    final surfaceY = bottomY - usableH * _currentFill;
    final waveAmp = 3.5 + _waveImpulse * 6.5;

    final liquidPath = Path()..moveTo(left - 8, bottomY + 8);
    const steps = 28;
    for (var i = 0; i <= steps; i++) {
      final t = i / steps;
      final px = left + w * t;
      final py = surfaceY +
          math.sin(t * math.pi * 2.2 + _time * 3.4) * waveAmp +
          math.cos(t * math.pi * 3.4 - _time * 2.8) * (waveAmp * 0.35);
      liquidPath.lineTo(px, py);
    }
    liquidPath
      ..lineTo(left + w + 8, bottomY + 8)
      ..close();

    canvas.drawPath(
      liquidPath,
      Paint()
        ..shader = ui.Gradient.linear(
          Offset(_glassCenterX, surfaceY - 8),
          Offset(_glassCenterX, bottomY + 6),
          [
            const Color(0xFF67E8F9).withValues(alpha: 0.88),
            const Color(0xFF06B6D4).withValues(alpha: 0.92),
            const Color(0xFF0284C7).withValues(alpha: 0.96),
          ],
        ),
    );

    final meniscus = Path();
    for (var i = 0; i <= steps; i++) {
      final t = i / steps;
      final px = left + w * t;
      final py = surfaceY + math.sin(t * math.pi * 2.2 + _time * 3.4) * waveAmp;
      if (i == 0) {
        meniscus.moveTo(px, py);
      } else {
        meniscus.lineTo(px, py);
      }
    }
    canvas.drawPath(
      meniscus,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.4
        ..color = const Color(0xFFE0F9FF).withValues(alpha: 0.92),
    );

    final bPaint = Paint()..color = Colors.white.withValues(alpha: 0.42);
    for (var i = 0; i < 6; i++) {
      final bt = (_time * 0.25 + i * 0.17) % 1.0;
      final bx = left + w * (0.26 + i * 0.095);
      final by = bottomY - (bottomY - surfaceY) * bt;
      if (by > surfaceY + 4) {
        canvas.drawCircle(Offset(bx, by), 1.6 + (i % 3) * 0.65, bPaint);
      }
    }

    canvas.restore();

    canvas.drawArc(
      Rect.fromLTRB(
        leftBottom + w * 0.03,
        bottomY - h * 0.13,
        rightBottom - w * 0.03,
        bottomY - h * 0.01,
      ),
      0.18,
      math.pi - 0.36,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.2
        ..strokeCap = StrokeCap.round
        ..color = Colors.white.withValues(alpha: 0.35),
    );

    final baseRimColor = _isLight
        ? const Color(0xFF0F172A).withValues(alpha: 0.28)
        : Colors.white.withValues(alpha: 0.45);
    final rimColor = _glassMissFlash > 0.1
        ? Color.lerp(
            baseRimColor,
            const Color(0xFFFB7185),
            _glassMissFlash,
          )!
        : _fullGlassOverflow
            ? const Color(0xFFFACC15).withValues(alpha: 0.88)
            : _glassCatchGlow > 0.05
            ? Color.lerp(
                baseRimColor,
                const Color(0xFF10B981),
                _glassCatchGlow,
              )!
            : urgency > 0.05
                ? Color.lerp(
                    baseRimColor,
                    const Color(0xFFFB923C),
                    urgency,
                  )!
                : baseRimColor;

    canvas.drawPath(
      glassPath,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.7 + _glassCatchGlow * 1.1 + urgency * 0.9
        ..color = rimColor,
    );

    canvas.drawOval(
      Rect.fromLTRB(leftTop, topY - 5, rightTop, topY + 7),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6 + _glassCatchGlow * 1.2 + urgency * 0.9
        ..color = rimColor.withValues(alpha: _isLight ? 0.65 : 0.8),
    );

    canvas.drawLine(
      Offset(leftTop + w * 0.07, topY + h * 0.11),
      Offset(leftBottom + w * 0.05, bottomY - h * 0.16),
      Paint()
        ..strokeWidth = 3.2
        ..strokeCap = StrokeCap.round
        ..color = Colors.white.withValues(alpha: _isLight ? 0.72 : 0.28),
    );
    canvas.drawLine(
      Offset(rightTop - w * 0.06, topY + h * 0.14),
      Offset(rightBottom - w * 0.05, bottomY - h * 0.22),
      Paint()
        ..strokeWidth = 1.8
        ..strokeCap = StrokeCap.round
        ..color = Colors.white.withValues(alpha: _isLight ? 0.46 : 0.16),
    );
  }

  Path _buildTeardropPath(double cx, double cy, double r) {
    final topY = cy - r * 1.25;
    final bottomY = cy + r * 0.92;
    return Path()
      ..moveTo(cx, topY)
      ..cubicTo(cx, topY, cx + r * 0.95, cy - r * 0.05, cx + r * 0.95, cy + r * 0.30)
      ..cubicTo(cx + r * 0.95, bottomY, cx + r * 0.48, bottomY, cx, bottomY)
      ..cubicTo(cx - r * 0.48, bottomY, cx - r * 0.95, bottomY, cx - r * 0.95, cy + r * 0.30)
      ..cubicTo(cx - r * 0.95, cy - r * 0.05, cx, topY, cx, topY)
      ..close();
  }

  void _renderFallingDroplet(Canvas canvas, double cx, double cy, double r) {
    final path = _buildTeardropPath(cx, cy, r);
    final haloColor = _isPullingToGlass
        ? const Color(0xFF34D399)
        : const Color(0xFF38BDF8);

    canvas.drawPath(
      path,
      Paint()
        ..color = haloColor.withValues(alpha: _isPullingToGlass ? 0.58 : 0.38)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 15),
    );

    canvas.drawPath(
      path,
      Paint()
        ..shader = ui.Gradient.radial(
          Offset(cx - r * 0.28, cy - r * 0.2),
          r * 1.4,
          _isPullingToGlass
              ? const [Color(0xFFECFDF5), Color(0xFF34D399), Color(0xFF0284C7)]
              : const [Color(0xFFF0FDFF), Color(0xFF38BDF8), Color(0xFF0369A1)],
          const [0.0, 0.55, 1.0],
        ),
    );

    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..color = Colors.white.withValues(alpha: 0.7),
    );

    canvas.save();
    canvas.translate(cx - r * 0.28, cy + r * 0.12);
    canvas.rotate(-0.30);
    canvas.drawOval(
      Rect.fromCenter(center: Offset.zero, width: r * 0.32, height: r * 0.62),
      Paint()..color = Colors.white.withValues(alpha: 0.72),
    );
    canvas.restore();
  }

  void _renderShockwaveRings(Canvas canvas) {
    for (final ring in _rings) {
      final t = (1.0 - ring.life / ring.maxLife).clamp(0.0, 1.0);
      final eased = 1.0 - math.pow(1.0 - t, 2.5);
      final radius = 14.0 + ring.maxRadius * eased;
      final alpha = (1.0 - t).clamp(0.0, 1.0);

      canvas.drawCircle(
        Offset(ring.x, ring.y),
        radius,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = (3.4 * alpha).clamp(0.6, 3.4)
          ..color = ring.color.withValues(alpha: 0.85 * alpha),
      );
    }
  }

  void _renderParticles(Canvas canvas) {
    final paint = Paint()..style = PaintingStyle.fill;
    for (final p in _particles) {
      final alpha = (p.life / p.maxLife).clamp(0.0, 1.0);
      paint.color = p.color.withValues(alpha: alpha);
      canvas.drawCircle(Offset(p.x, p.y), p.radius * (0.4 + alpha * 0.6), paint);
    }
  }

  /// Daily Drop's signature Aqua-Mist hydro-ripple swipe arc (luminous cyan & mist droplets).
  void _renderHydroWaveTrail(Canvas canvas) {
    if (_rippleTrail.length < 2) return;

    for (var i = 1; i < _rippleTrail.length; i++) {
      final prev = _rippleTrail[i - 1];
      final curr = _rippleTrail[i];
      final progress = i / _rippleTrail.length;
      final fade = (1.0 - curr.age / 0.22).clamp(0.0, 1.0);
      final width = (progress * 8.5) * fade;
      if (width <= 0.4) continue;

      canvas.drawLine(
        prev.pos,
        curr.pos,
        Paint()
          ..color = (_isLight ? const Color(0xFF0284C7) : const Color(0xFF38BDF8))
              .withValues(alpha: (_isLight ? 0.56 : 0.48) * fade)
          ..strokeWidth = width * 2.0
          ..strokeCap = StrokeCap.round
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7),
      );
      canvas.drawLine(
        prev.pos,
        curr.pos,
        Paint()
          ..color = (_isLight ? const Color(0xFF38BDF8) : const Color(0xFFE0F9FF))
              .withValues(alpha: 0.92 * fade)
          ..strokeWidth = width * 0.65
          ..strokeCap = StrokeCap.round,
      );

      // Trailing water-mist droplets along the arc
      if (i % 3 == 0 && fade > 0.35) {
        canvas.drawCircle(
          curr.pos + Offset(0, (i % 2 == 0 ? 5.0 : -5.0)),
          1.8 * fade,
          Paint()
            ..color =
                (_isLight ? const Color(0xFF0EA5E9) : const Color(0xFF67E8F9))
                    .withValues(alpha: 0.72 * fade),
        );
      }
    }
  }
}
