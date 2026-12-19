import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flame/game.dart';
import 'package:flutter/material.dart';

enum DropActionOutcome { caught, burst, missed }

class _BladePoint {
  _BladePoint(this.pos, this.age);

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

class _Particle {
  _Particle({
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

class _DropHalf {
  _DropHalf({
    required this.x,
    required this.y,
    required this.vx,
    required this.vy,
    required this.angle,
    required this.vAngle,
    required this.isLeft,
  });

  double x;
  double y;
  double vx;
  double vy;
  double angle;
  double vAngle;
  double life = 0.72;
  final bool isLeft;
}

/// Real-time 60fps Flutter Flame physics engine for Catch the Drop:
/// - Fixed crystal tumbler glass locked permanently at the bottom center.
/// - Automatic gravity-falling 3D water droplet with live ValueNotifier position
///   so the frosted headline pill glides smoothly above it.
/// - Fruit-Ninja glowing neon blade trail with segment-circle slice collision
///   that physically splits the droplet into two flying halves + sparkle burst.
/// - Tactile drag-down-to-glass catch physics with liquid crown splash particles.
/// - If the falling droplet reaches the glass rim untouched -> MISSED.
class CatchTheDropFlameGame extends FlameGame {
  CatchTheDropFlameGame({
    required this.onRoundResolved,
  });

  final void Function(DropActionOutcome outcome) onRoundResolved;

  /// Exposed position of the active droplet so the Flutter headline pill can
  /// float right above it with crisp typography and zero layout jank.
  final ValueNotifier<Offset?> dropPositionNotifier = ValueNotifier<Offset?>(null);

  /// Live gesture intent ('none', 'catch', 'burst') for subtle visual feedback.
  final ValueNotifier<String> intentNotifier = ValueNotifier<String>('none');

  // Ambient & glass animation state
  double _time = 0;
  double _targetFill = 0.28;
  double _currentFill = 0.28;
  double _waveImpulse = 0;
  double _glassCatchGlow = 0;
  double _glassMissFlash = 0;

  // Active drop physics
  bool _isPlaying = false;
  bool _isPaused = false;
  bool _pendingSpawn = false;
  double _pendingSpawnDuration = 8.5;
  double _dropX = 0;
  double _dropY = 0;
  double _fallSpeed = 48;
  final double _dropRadius = 32;

  // Pointer / gesture state
  bool _pointerDown = false;
  bool _isDraggingToCatch = false;
  Offset _pointerStart = Offset.zero;
  Offset _lastPointer = Offset.zero;
  final List<_BladePoint> _bladeTrail = [];

  // Particle & slice half pools
  final List<_Particle> _particles = [];
  final List<_DropHalf> _dropHalves = [];
  final math.Random _rng = math.Random();

  static final List<_BubbleSeed> _bubbles = [
    _BubbleSeed(0.08, 3.0, 0.05, 0.11),
    _BubbleSeed(0.18, 4.4, 0.38, 0.09),
    _BubbleSeed(0.28, 2.2, 0.72, 0.13),
    _BubbleSeed(0.41, 3.6, 0.19, 0.10),
    _BubbleSeed(0.55, 2.5, 0.61, 0.12),
    _BubbleSeed(0.68, 4.8, 0.84, 0.08),
    _BubbleSeed(0.79, 3.1, 0.27, 0.11),
    _BubbleSeed(0.89, 2.4, 0.51, 0.13),
    _BubbleSeed(0.14, 2.0, 0.91, 0.10),
    _BubbleSeed(0.62, 2.8, 0.12, 0.12),
    _BubbleSeed(0.84, 4.0, 0.66, 0.09),
    _BubbleSeed(0.34, 3.2, 0.44, 0.10),
  ];

  // Fixed crystal glass geometry anchored permanently at the bottom center
  double get _glassWidth => (size.x * 0.48).clamp(152.0, 196.0);
  double get _glassHeight => (size.y * 0.21).clamp(102.0, 130.0);
  double get _glassBottomY => size.y - 18.0;
  double get _glassTopY => _glassBottomY - _glassHeight;
  double get _glassCenterX => size.x * 0.5;
  double get _spawnY => (size.y * 0.24).clamp(124.0, 168.0);

  @override
  Color backgroundColor() => const Color(0x00000000);

  void setFillRatio(double ratio) {
    _targetFill = ratio.clamp(0.18, 0.92);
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

  /// Spawns a fresh falling droplet at the top center for a new round.
  void spawnDrop({double durationSeconds = 8.5}) {
    if (size.x <= 0 || size.y <= 0) {
      _pendingSpawn = true;
      _pendingSpawnDuration = durationSeconds;
      return;
    }
    _pendingSpawn = false;
    _isPlaying = true;
    _pointerDown = false;
    _isDraggingToCatch = false;
    _bladeTrail.clear();
    _dropHalves.clear();
    _dropX = size.x * 0.5;
    _dropY = _spawnY;
    final travelDist = math.max(120.0, (_glassTopY - 8) - _spawnY);
    _fallSpeed = travelDist / durationSeconds;
    dropPositionNotifier.value = Offset(_dropX, _dropY);
    intentNotifier.value = 'none';
  }

  /// Stops active drop without spawning (used for Intro & Victory backdrop).
  void setIdleMode({double? fillRatio}) {
    _isPlaying = false;
    _pointerDown = false;
    _isDraggingToCatch = false;
    _bladeTrail.clear();
    dropPositionNotifier.value = null;
    intentNotifier.value = 'none';
    if (fillRatio != null) {
      _targetFill = fillRatio.clamp(0.18, 0.92);
    }
  }

  // ==================== GESTURE HANDLERS (FRUIT NINJA SLICE & DRAG TO GLASS) ====================

  void handlePointerDown(Offset localPos) {
    if (!_isPlaying || _isPaused) return;
    _pointerDown = true;
    _pointerStart = localPos;
    _lastPointer = localPos;
    _isDraggingToCatch = false;
    _bladeTrail.add(_BladePoint(localPos, 0));
  }

  void handlePointerMove(Offset localPos) {
    if (!_isPlaying || _isPaused || !_pointerDown) return;

    final prev = _lastPointer;
    final totalDelta = localPos - _pointerStart;
    final stepDelta = localPos - prev;
    _lastPointer = localPos;

    // Determine gesture intent dynamically:
    // 1) Pulling downward -> lock droplet to finger and drag smoothly into the fixed glass
    // 2) Swiping sideways/diagonally -> glowing Fruit-Ninja blade trail & slice collision!
    if (!_isDraggingToCatch &&
        totalDelta.dy > 20 &&
        totalDelta.dy > totalDelta.dx.abs() * 1.15) {
      final nearDropOrDownDrag =
          (Offset(_dropX, _dropY) - _pointerStart).distance < 135 ||
              totalDelta.dy > 34;
      if (nearDropOrDownDrag) {
        _isDraggingToCatch = true;
        _bladeTrail.clear();
        intentNotifier.value = 'catch';
      }
    }

    if (_isDraggingToCatch) {
      // Smoothly pull the droplet toward the fixed glass rim
      _dropX = (_dropX + stepDelta.dx * 0.35).clamp(
        size.x * 0.24,
        size.x * 0.76,
      );
      _dropY = (_dropY + math.max(0, stepDelta.dy * 1.15)).clamp(
        _spawnY * 0.8,
        _glassTopY + 12,
      );
      dropPositionNotifier.value = Offset(_dropX, _dropY);

      // Entering the fixed crystal glass rim -> instant CATCH!
      if (_dropY >= _glassTopY - 10) {
        _triggerCatch();
      }
      return;
    }

    // Fruit-Ninja katana blade trail
    _bladeTrail.add(_BladePoint(localPos, 0));
    if (_bladeTrail.length > 26) {
      _bladeTrail.removeAt(0);
    }

    final isHorizontalSlice =
        totalDelta.dx.abs() > 26 && totalDelta.dx.abs() > totalDelta.dy.abs() * 0.75;
    if (isHorizontalSlice) {
      intentNotifier.value = 'burst';
    }

    // True segment-vs-circle intersection against the falling droplet (generous hitbox)
    final hitDrop = _segmentIntersectsCircle(
      prev,
      localPos,
      Offset(_dropX, _dropY),
      _dropRadius + 24,
    );
    final fastEnough = stepDelta.distance > 7 || totalDelta.dx.abs() > 38;
    if (hitDrop && fastEnough && totalDelta.dx.abs() >= totalDelta.dy.abs() * 0.55) {
      _triggerSliceBurst(stepDelta.dx >= 0 ? 1.0 : -1.0);
    }
  }

  void handlePointerUp(Offset velocity) {
    if (!_isPlaying || _isPaused) {
      _pointerDown = false;
      _isDraggingToCatch = false;
      return;
    }
    final totalDelta = _lastPointer - _pointerStart;
    final wasDragging = _isDraggingToCatch;
    _pointerDown = false;
    _isDraggingToCatch = false;
    intentNotifier.value = 'none';

    // Decisive downward drag or downward flick -> CATCH into fixed glass!
    if ((wasDragging && totalDelta.dy >= 58) ||
        (velocity.dy > 440 && velocity.dy > velocity.dx.abs() * 1.1)) {
      _triggerCatch();
      return;
    }

    // Decisive fast horizontal swipe across playfield (even slightly above/below droplet) -> BURST!
    if (totalDelta.dx.abs() >= 76 &&
        totalDelta.dx.abs() > totalDelta.dy.abs() * 1.15) {
      _triggerSliceBurst(totalDelta.dx >= 0 ? 1.0 : -1.0);
    }
  }

  void _triggerCatch() {
    if (!_isPlaying) return;
    _isPlaying = false;
    _pointerDown = false;
    _isDraggingToCatch = false;
    dropPositionNotifier.value = null;
    intentNotifier.value = 'none';

    _waveImpulse = 1.0;
    _spawnWaterSplash(_glassCenterX, _glassTopY + 14);
    onRoundResolved(DropActionOutcome.caught);
  }

  void _triggerSliceBurst(double dirX) {
    if (!_isPlaying) return;
    _isPlaying = false;
    _pointerDown = false;
    _isDraggingToCatch = false;
    final cx = _dropX;
    final cy = _dropY;
    dropPositionNotifier.value = null;
    intentNotifier.value = 'none';

    // Physically split the droplet into 2 halves flying apart with spin & gravity!
    _dropHalves
      ..clear()
      ..addAll([
        _DropHalf(
          x: cx - 10,
          y: cy,
          vx: -140 - dirX * 35,
          vy: -130,
          angle: -0.25,
          vAngle: -4.2,
          isLeft: true,
        ),
        _DropHalf(
          x: cx + 10,
          y: cy,
          vx: 140 + dirX * 35,
          vy: -115,
          angle: 0.25,
          vAngle: 4.2,
          isLeft: false,
        ),
      ]);

    _spawnSliceStarburst(cx, cy);
    onRoundResolved(DropActionOutcome.burst);
  }

  void _triggerMissedAtGlass() {
    if (!_isPlaying) return;
    _isPlaying = false;
    _pointerDown = false;
    _isDraggingToCatch = false;
    dropPositionNotifier.value = null;
    intentNotifier.value = 'none';

    _glassMissFlash = 1.0;
    _waveImpulse = 0.55;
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
    for (var i = 0; i < 24; i++) {
      final spread = (_rng.nextDouble() - 0.5) * 2.1;
      final speed = 150 + _rng.nextDouble() * 210;
      _particles.add(
        _Particle(
          x: x + (_rng.nextDouble() - 0.5) * 32,
          y: y,
          vx: math.sin(spread) * speed,
          vy: -math.cos(spread * 0.6).abs() * speed - 60,
          radius: 2.6 + _rng.nextDouble() * 3.8,
          color: colors[i % colors.length],
          life: 0.72 + _rng.nextDouble() * 0.25,
          maxLife: 0.95,
          gravity: 560,
        ),
      );
    }
  }

  void _spawnSliceStarburst(double x, double y) {
    const colors = [
      Color(0xFFF472B6),
      Color(0xFFC084FC),
      Color(0xFFFDE68A),
      Color(0xFF67E8F9),
      Colors.white,
    ];
    for (var i = 0; i < 30; i++) {
      final angle = (i / 30) * math.pi * 2 + _rng.nextDouble() * 0.2;
      final speed = 120 + _rng.nextDouble() * 260;
      _particles.add(
        _Particle(
          x: x,
          y: y,
          vx: math.cos(angle) * speed,
          vy: math.sin(angle) * speed,
          radius: 2.2 + _rng.nextDouble() * 3.8,
          color: colors[i % colors.length],
          life: 0.55 + _rng.nextDouble() * 0.3,
          maxLife: 0.85,
          gravity: 160,
        ),
      );
    }
  }

  void _spawnMissSplash(double x, double y) {
    const colors = [Color(0xFFFB7185), Color(0xFFFDA4AF), Color(0xFFF97316)];
    for (var i = 0; i < 14; i++) {
      final spread = (_rng.nextDouble() - 0.5) * 2.0;
      final speed = 90 + _rng.nextDouble() * 140;
      _particles.add(
        _Particle(
          x: x + (_rng.nextDouble() - 0.5) * 26,
          y: y,
          vx: math.sin(spread) * speed,
          vy: -math.cos(spread * 0.5).abs() * speed - 30,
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

  // ==================== 60FPS PHYSICS UPDATE LOOP ====================

  @override
  void update(double dt) {
    super.update(dt);
    final safeDt = dt.clamp(0.0, 0.05);
    _time += safeDt;

    // Smooth water fill & glow springs
    _currentFill += (_targetFill - _currentFill) * math.min(1.0, safeDt * 4.5);
    _waveImpulse = math.max(0.0, _waveImpulse - safeDt * 1.45);
    _glassMissFlash = math.max(0.0, _glassMissFlash - safeDt * 1.8);
    final targetGlow = _isDraggingToCatch ? 1.0 : 0.0;
    _glassCatchGlow += (targetGlow - _glassCatchGlow) * math.min(1.0, safeDt * 8.0);

    // Fade Fruit-Ninja blade trail points
    for (var i = _bladeTrail.length - 1; i >= 0; i--) {
      _bladeTrail[i].age += safeDt;
      if (_bladeTrail[i].age > 0.19) {
        _bladeTrail.removeAt(i);
      }
    }

    // Automatic gravity fall of active droplet
    if (_isPlaying && !_isPaused && !_isDraggingToCatch) {
      _dropY += _fallSpeed * safeDt;
      dropPositionNotifier.value = Offset(_dropX, _dropY);

      // Reached the fixed crystal glass untouched -> MISSED!
      if (_dropY >= _glassTopY - 4) {
        _triggerMissedAtGlass();
      }
    }

    // Update split droplet halves physics
    for (var i = _dropHalves.length - 1; i >= 0; i--) {
      final h = _dropHalves[i];
      h.x += h.vx * safeDt;
      h.y += h.vy * safeDt;
      h.vy += 640 * safeDt;
      h.angle += h.vAngle * safeDt;
      h.life -= safeDt;
      if (h.life <= 0) {
        _dropHalves.removeAt(i);
      }
    }

    // Update burst / splash particles
    for (var i = _particles.length - 1; i >= 0; i--) {
      final p = _particles[i];
      p.x += p.vx * safeDt;
      p.y += p.vy * safeDt;
      p.vy += p.gravity * safeDt;
      p.life -= safeDt;
      if (p.life <= 0) {
        _particles.removeAt(i);
      }
    }
  }

  // ==================== 60FPS CANVAS RENDERING ====================

  @override
  void render(Canvas canvas) {
    super.render(canvas);
    if (size.x <= 0 || size.y <= 0) return;

    _renderOceanBubbles(canvas);
    _renderFixedCrystalGlass(canvas);

    if (_isPlaying) {
      if (_isDraggingToCatch) {
        _renderCatchGuideBeam(canvas);
      }
      _renderFallingDroplet(canvas, _dropX, _dropY, _dropRadius);
    }

    _renderDropHalves(canvas);
    _renderParticles(canvas);
    _renderBladeTrail(canvas);
  }

  void _renderOceanBubbles(Canvas canvas) {
    final paint = Paint()..style = PaintingStyle.fill;
    for (final b in _bubbles) {
      final t = (_time * b.speed + b.phase) % 1.0;
      final y = size.y * (1.04 - t * 1.08);
      final drift = math.sin(t * math.pi * 2 + b.phase * 8) * 6.0;
      final x = size.x * b.nx + drift;
      final alpha = math.sin(t * math.pi).clamp(0.0, 1.0) * 0.30;
      paint.color = const Color(0xFF7DD3FC).withValues(alpha: alpha);
      canvas.drawCircle(Offset(x, y), b.radius, paint);
    }
  }

  void _renderCatchGuideBeam(Canvas canvas) {
    final beamPaint = Paint()
      ..shader = ui.Gradient.linear(
        Offset(_dropX, _dropY),
        Offset(_glassCenterX, _glassTopY),
        [
          const Color(0xFF34D399).withValues(alpha: 0.45),
          const Color(0xFF10B981).withValues(alpha: 0.05),
        ],
      )
      ..strokeWidth = 2.6
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(
      Offset(_dropX, _dropY + _dropRadius * 0.6),
      Offset(_glassCenterX, _glassTopY + 4),
      beamPaint,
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

    // Ambient turquoise glow beneath fixed glass
    final glowColor = _glassMissFlash > 0.1
        ? const Color(0xFFFB7185).withValues(alpha: 0.38 * _glassMissFlash)
        : _glassCatchGlow > 0.1
            ? const Color(0xFF34D399).withValues(alpha: 0.36)
            : const Color(0xFF22D3EE).withValues(alpha: 0.24);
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

    // Inner clipped sloshing liquid
    canvas.save();
    canvas.clipPath(glassPath);

    canvas.drawPath(
      glassPath,
      Paint()
        ..shader = ui.Gradient.linear(
          Offset(_glassCenterX, topY),
          Offset(_glassCenterX, bottomY),
          [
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
          math.sin(t * math.pi * 2.2 + _time * 3.2) * waveAmp +
          math.cos(t * math.pi * 3.4 - _time * 2.6) * (waveAmp * 0.35);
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

    // Bright surface meniscus line
    final meniscus = Path();
    for (var i = 0; i <= steps; i++) {
      final t = i / steps;
      final px = left + w * t;
      final py = surfaceY + math.sin(t * math.pi * 2.2 + _time * 3.2) * waveAmp;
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

    // Micro bubbles inside liquid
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

    // Thick crystal base reflection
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

    // Glass outer contour
    final rimColor = _glassMissFlash > 0.1
        ? Color.lerp(
            Colors.white.withValues(alpha: 0.45),
            const Color(0xFFFB7185),
            _glassMissFlash,
          )!
        : _glassCatchGlow > 0.05
            ? Color.lerp(
                Colors.white.withValues(alpha: 0.45),
                const Color(0xFF34D399),
                _glassCatchGlow,
              )!
            : Colors.white.withValues(alpha: 0.45);

    canvas.drawPath(
      glassPath,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.7 + _glassCatchGlow * 1.1
        ..color = rimColor,
    );

    // Top oval opening rim
    canvas.drawOval(
      Rect.fromLTRB(leftTop, topY - 5, rightTop, topY + 7),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6 + _glassCatchGlow * 1.2
        ..color = rimColor.withValues(alpha: 0.78),
    );

    // Left & right glass highlights
    canvas.drawLine(
      Offset(leftTop + w * 0.07, topY + h * 0.11),
      Offset(leftBottom + w * 0.05, bottomY - h * 0.16),
      Paint()
        ..strokeWidth = 3.2
        ..strokeCap = StrokeCap.round
        ..color = Colors.white.withValues(alpha: 0.28),
    );
    canvas.drawLine(
      Offset(rightTop - w * 0.06, topY + h * 0.14),
      Offset(rightBottom - w * 0.05, bottomY - h * 0.22),
      Paint()
        ..strokeWidth = 1.8
        ..strokeCap = StrokeCap.round
        ..color = Colors.white.withValues(alpha: 0.16),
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
    final haloColor = _isDraggingToCatch
        ? const Color(0xFF34D399)
        : const Color(0xFF38BDF8);

    // Soft outer glow
    canvas.drawPath(
      path,
      Paint()
        ..color = haloColor.withValues(alpha: _isDraggingToCatch ? 0.55 : 0.36)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 14),
    );

    // Translucent 3D water fill
    canvas.drawPath(
      path,
      Paint()
        ..shader = ui.Gradient.radial(
          Offset(cx - r * 0.28, cy - r * 0.2),
          r * 1.4,
          _isDraggingToCatch
              ? const [Color(0xFFECFDF5), Color(0xFF34D399), Color(0xFF0284C7)]
              : const [Color(0xFFF0FDFF), Color(0xFF38BDF8), Color(0xFF0369A1)],
          const [0.0, 0.55, 1.0],
        ),
    );

    // Glossy rim
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..color = Colors.white.withValues(alpha: 0.68),
    );

    // Specular highlight oval
    canvas.save();
    canvas.translate(cx - r * 0.28, cy + r * 0.12);
    canvas.rotate(-0.30);
    canvas.drawOval(
      Rect.fromCenter(center: Offset.zero, width: r * 0.32, height: r * 0.62),
      Paint()..color = Colors.white.withValues(alpha: 0.72),
    );
    canvas.restore();
  }

  void _renderDropHalves(Canvas canvas) {
    for (final h in _dropHalves) {
      final alpha = (h.life / 0.72).clamp(0.0, 1.0);
      canvas.save();
      canvas.translate(h.x, h.y);
      canvas.rotate(h.angle);
      final r = _dropRadius * 0.85;
      canvas.clipRect(
        h.isLeft
            ? Rect.fromLTWH(-r * 1.3, -r * 1.5, r * 1.3, r * 3.0)
            : Rect.fromLTWH(0, -r * 1.5, r * 1.3, r * 3.0),
      );
      final path = _buildTeardropPath(0, 0, r);
      canvas.drawPath(
        path,
        Paint()..color = const Color(0xFF38BDF8).withValues(alpha: 0.85 * alpha),
      );
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.8
          ..color = const Color(0xFFF472B6).withValues(alpha: 0.9 * alpha),
      );
      canvas.restore();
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

  /// Fruit-Ninja tapered glowing katana blade trail!
  void _renderBladeTrail(Canvas canvas) {
    if (_bladeTrail.length < 2) return;

    for (var i = 1; i < _bladeTrail.length; i++) {
      final prev = _bladeTrail[i - 1];
      final curr = _bladeTrail[i];
      final progress = i / _bladeTrail.length;
      final fade = (1.0 - curr.age / 0.19).clamp(0.0, 1.0);
      final width = (progress * 10.0) * fade;
      if (width <= 0.4) continue;

      // Outer neon pink/violet blade glow
      canvas.drawLine(
        prev.pos,
        curr.pos,
        Paint()
          ..color = const Color(0xFFF472B6).withValues(alpha: 0.55 * fade)
          ..strokeWidth = width * 2.1
          ..strokeCap = StrokeCap.round
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
      );
      // Inner razor-white core
      canvas.drawLine(
        prev.pos,
        curr.pos,
        Paint()
          ..color = Colors.white.withValues(alpha: 0.95 * fade)
          ..strokeWidth = width * 0.72
          ..strokeCap = StrokeCap.round,
      );
    }
  }
}
