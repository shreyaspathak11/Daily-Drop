import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'package:daily_drop/core/animations/motion_curves.dart';
import 'package:daily_drop/core/theme/app_theme.dart';
import 'package:daily_drop/core/utils/size_config.dart';
import 'package:daily_drop/domain/entities/drop_entity.dart';

class ReactionChipButton extends StatefulWidget {
  const ReactionChipButton({
    super.key,
    required this.reaction,
    required this.onTap,
    this.showLabel = false,
    this.instagramStyle = false,
    this.verticalStyle = false,
  });

  final ReactionSummary reaction;
  final VoidCallback onTap;
  final bool showLabel;
  final bool instagramStyle;
  final bool verticalStyle;

  @override
  State<ReactionChipButton> createState() => _ReactionChipButtonState();
}

class _ReactionChipButtonState extends State<ReactionChipButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 580),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Color _signalAccent(AppPalette palette) => switch (widget.reaction.emoji) {
        '💡' => const Color(0xFFF59E0B),
        '⚡' => const Color(0xFF0EA5E9),
        '👎' => const Color(0xFFF43F5E),
        _ => palette.accent,
      };

  void _handleTap() {
    final willActivate = !widget.reaction.reactedByMe;
    if (willActivate) {
      if (widget.reaction.isNegative) {
        MotionCurves.tapTick();
      } else {
        MotionCurves.impactLight();
      }
      _controller.forward(from: 0);
    } else {
      MotionCurves.tapTick();
    }
    widget.onTap();
  }

  Matrix4 _emojiTransform(double t) {
    if (t <= 0 || t >= 1) return Matrix4.identity();

    switch (widget.reaction.emoji) {
      case '👎':
        final dx = math.sin(t * math.pi * 3.0) * 3.5 * (1.0 - t);
        return Matrix4.translationValues(dx, 0, 0);
      case '💡':
        final pop = math.sin(t * math.pi);
        final scale = 1.0 + 0.36 * pop * (1.0 - t * 0.35);
        final dy = -4.5 * pop;
        return Matrix4.translationValues(0, dy, 0)
          ..multiply(Matrix4.diagonal3Values(scale, scale, 1.0));
      case '⚡':
        final jitter = math.sin(t * math.pi * 4.0) * 2.0 * (1.0 - t);
        final scale = 1.0 + 0.34 * math.sin(t * math.pi);
        final rot = math.sin(t * math.pi * 3.0) * 0.18 * (1.0 - t);
        return Matrix4.translationValues(jitter, -jitter.abs(), 0)
          ..rotateZ(rot)
          ..multiply(Matrix4.diagonal3Values(scale, scale, 1.0));
      case '👍':
      default:
        final pop = math.sin(t * math.pi);
        final scale = 1.0 + 0.38 * pop * (1.0 - t * 0.25);
        final rot = -0.26 * math.sin(t * math.pi * 1.5) * (1.0 - t);
        return Matrix4.translationValues(0, -2.5 * pop, 0)
          ..rotateZ(rot)
          ..multiply(Matrix4.diagonal3Values(scale, scale, 1.0));
    }
  }

  String get _compactLabel => switch (widget.reaction.emoji) {
        '👍' => 'Useful',
        '💡' => 'Insight',
        '⚡' => 'Breaking',
        '👎' => 'Skip',
        _ => widget.reaction.label,
      };

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final active = widget.reaction.reactedByMe;
    final negative = widget.reaction.isNegative;
    final accent = _signalAccent(palette);
    final activeBg = accent.withValues(alpha: palette.isLight ? 0.12 : 0.2);

    if (widget.verticalStyle) {
      return Tooltip(
        message: widget.reaction.tooltip,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: _handleTap,
          child: AnimatedBuilder(
            animation: _controller,
            builder: (context, child) {
              final t = _controller.value;
              final burstingPositive = !negative && t > 0 && t < 1;

              return Stack(
                clipBehavior: Clip.none,
                alignment: Alignment.center,
                children: [
                  if (burstingPositive)
                    Positioned.fill(
                      child: IgnorePointer(
                        child: CustomPaint(
                          painter: _ReactionBurstPainter(
                            progress: t,
                            color: accent,
                          ),
                        ),
                      ),
                    ),
                  if (burstingPositive)
                    Positioned(
                      top: -8 - (26 * Curves.easeOutCubic.transform(t)),
                      child: IgnorePointer(
                        child: Opacity(
                          opacity: (1.0 - t).clamp(0.0, 1.0),
                          child: Transform.scale(
                            scale: 0.9 + 0.35 * math.sin(t * math.pi),
                            child: Text(
                              widget.reaction.emoji,
                              style: TextStyle(fontSize: SizeConfig.sp(18)),
                            ),
                          ),
                        ),
                      ),
                    ),
                  AnimatedContainer(
                    duration: MotionCurves.fast,
                    width: SizeConfig.w(44),
                    padding: EdgeInsets.symmetric(
                      vertical: SizeConfig.h(8),
                    ),
                    decoration: BoxDecoration(
                      color: active ? activeBg : palette.surface,
                      borderRadius: BorderRadius.circular(SizeConfig.r(16)),
                      border: Border.all(
                        color: active ? accent : palette.border,
                      ),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Transform(
                          alignment: Alignment.center,
                          transform: _emojiTransform(t),
                          child: Text(
                            widget.reaction.emoji,
                            style: TextStyle(fontSize: SizeConfig.sp(20)),
                          ),
                        ),
                        if (widget.reaction.showPublicCount &&
                            widget.reaction.count > 0) ...[
                          SizedBox(height: SizeConfig.h(3)),
                          Text(
                            '${widget.reaction.count}',
                            style: AppFonts.label(
                              size: SizeConfig.sp(11),
                              weight: FontWeight.w800,
                              color: active ? accent : palette.textPrimary,
                              letterSpacing: 0,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      );
    }

    if (widget.instagramStyle) {
      return Tooltip(
        message: widget.reaction.tooltip,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: _handleTap,
          child: AnimatedBuilder(
            animation: _controller,
            builder: (context, child) {
              final t = _controller.value;
              final burstingPositive = !negative && t > 0 && t < 1;

              return Stack(
                clipBehavior: Clip.none,
                alignment: Alignment.center,
                children: [
                  if (burstingPositive)
                    Positioned.fill(
                      child: IgnorePointer(
                        child: CustomPaint(
                          painter: _ReactionBurstPainter(
                            progress: t,
                            color: accent,
                          ),
                        ),
                      ),
                    ),
                  if (burstingPositive)
                    Positioned(
                      top: -8 - (28 * Curves.easeOutCubic.transform(t)),
                      child: IgnorePointer(
                        child: Opacity(
                          opacity: (1.0 - t).clamp(0.0, 1.0),
                          child: Transform.scale(
                            scale: 0.9 + 0.38 * math.sin(t * math.pi),
                            child: Text(
                              widget.reaction.emoji,
                              style: TextStyle(fontSize: SizeConfig.sp(18)),
                            ),
                          ),
                        ),
                      ),
                    ),
                  AnimatedContainer(
                    duration: MotionCurves.fast,
                    width: double.infinity,
                    padding: EdgeInsets.symmetric(
                      horizontal: SizeConfig.w(4),
                      vertical: SizeConfig.h(6),
                    ),
                    decoration: BoxDecoration(
                      color: active ? activeBg : Colors.transparent,
                      borderRadius: BorderRadius.circular(SizeConfig.r(14)),
                      border: Border.all(
                        color: active ? accent : Colors.transparent,
                      ),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Transform(
                              alignment: Alignment.center,
                              transform: _emojiTransform(t),
                              child: Text(
                                widget.reaction.emoji,
                                style: TextStyle(
                                  fontSize: SizeConfig.sp(21),
                                ),
                              ),
                            ),
                            if (widget.reaction.showPublicCount &&
                                widget.reaction.count > 0) ...[
                              SizedBox(width: SizeConfig.w(4)),
                              AnimatedSwitcher(
                                duration: const Duration(milliseconds: 220),
                                transitionBuilder: (child, anim) =>
                                    FadeTransition(
                                  opacity: anim,
                                  child: SlideTransition(
                                    position: Tween<Offset>(
                                      begin: const Offset(0, 0.35),
                                      end: Offset.zero,
                                    ).animate(anim),
                                    child: child,
                                  ),
                                ),
                                child: Text(
                                  '${widget.reaction.count}',
                                  key: ValueKey<int>(widget.reaction.count),
                                  style: AppFonts.label(
                                    size: SizeConfig.sp(12.5),
                                    weight: FontWeight.w800,
                                    color: active ? accent : palette.textPrimary,
                                    letterSpacing: 0,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                        SizedBox(height: SizeConfig.h(3)),
                        Text(
                          _compactLabel,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppFonts.label(
                            size: SizeConfig.sp(9.8),
                            weight: active ? FontWeight.w700 : FontWeight.w500,
                            color: active ? accent : palette.textMuted,
                            letterSpacing: 0,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      );
    }

    return Tooltip(
      message: widget.reaction.tooltip,
      child: GestureDetector(
        onTap: _handleTap,
        child: AnimatedBuilder(
          animation: _controller,
          builder: (context, child) {
            final t = _controller.value;
            final burstingPositive = !negative && t > 0 && t < 1;

            return Stack(
              clipBehavior: Clip.none,
              alignment: Alignment.center,
              children: [
                if (burstingPositive)
                  Positioned.fill(
                    child: IgnorePointer(
                      child: CustomPaint(
                        painter: _ReactionBurstPainter(
                          progress: t,
                          color: accent,
                        ),
                      ),
                    ),
                  ),
                if (burstingPositive)
                  Positioned(
                    top: -6 - (26 * Curves.easeOutCubic.transform(t)),
                    child: IgnorePointer(
                      child: Opacity(
                        opacity: (1.0 - t).clamp(0.0, 1.0),
                        child: Transform.scale(
                          scale: 0.85 + 0.35 * math.sin(t * math.pi),
                          child: Text(
                            widget.reaction.emoji,
                            style: TextStyle(fontSize: SizeConfig.sp(13)),
                          ),
                        ),
                      ),
                    ),
                  ),
                AnimatedContainer(
                  duration: MotionCurves.fast,
                  padding: EdgeInsets.symmetric(
                    horizontal:
                        SizeConfig.w(widget.showLabel ? 11 : 8.5),
                    vertical: SizeConfig.h(widget.showLabel ? 7 : 6),
                  ),
                  decoration: BoxDecoration(
                    color: active
                        ? activeBg
                        : (widget.showLabel
                            ? palette.surface
                            : palette.background),
                    borderRadius: BorderRadius.circular(SizeConfig.r(999)),
                    border: Border.all(
                      color: active ? accent : palette.border,
                    ),
                    boxShadow: active && !negative
                        ? [
                            BoxShadow(
                              color: accent.withValues(alpha: 0.22),
                              blurRadius: 10,
                              spreadRadius: 0,
                            ),
                          ]
                        : null,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Transform(
                        alignment: Alignment.center,
                        transform: _emojiTransform(t),
                        child: Text(
                          widget.reaction.emoji,
                          style: TextStyle(
                            fontSize:
                                SizeConfig.sp(widget.showLabel ? 14 : 12.5),
                          ),
                        ),
                      ),
                      if (widget.showLabel) ...[
                        SizeConfig.horizontalSpacer(1.2),
                        Text(
                          widget.reaction.label,
                          style: AppFonts.label(
                            size: SizeConfig.sp(11.5),
                            weight: FontWeight.w600,
                            color: active ? accent : palette.textSecondary,
                            letterSpacing: 0,
                          ),
                        ),
                      ],
                      if (widget.reaction.showPublicCount &&
                          widget.reaction.count > 0) ...[
                        SizedBox(width: SizeConfig.w(4)),
                        AnimatedSwitcher(
                          duration: const Duration(milliseconds: 220),
                          transitionBuilder: (child, anim) => FadeTransition(
                            opacity: anim,
                            child: SlideTransition(
                              position: Tween<Offset>(
                                begin: const Offset(0, 0.35),
                                end: Offset.zero,
                              ).animate(anim),
                              child: child,
                            ),
                          ),
                          child: Text(
                            '${widget.reaction.count}',
                            key: ValueKey<int>(widget.reaction.count),
                            style: AppFonts.label(
                              size: SizeConfig.sp(11),
                              weight: FontWeight.w700,
                              color: active ? accent : palette.textPrimary,
                              letterSpacing: 0,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _ReactionBurstPainter extends CustomPainter {
  _ReactionBurstPainter({
    required this.progress,
    required this.color,
  });

  final double progress;
  final Color color;

  static const int _sparkCount = 6;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final eased = Curves.easeOutCubic.transform(progress);
    final fade = (1.0 - progress).clamp(0.0, 1.0);

    // Expanding radial shockwave ring
    final maxRadius = math.max(size.width, size.height) * 0.82;
    final ringRadius = (size.height * 0.42) + (maxRadius - size.height * 0.42) * eased;
    final ringPaint = Paint()
      ..color = color.withValues(alpha: 0.65 * fade)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0 * fade + 0.5;
    canvas.drawCircle(center, ringRadius, ringPaint);

    // Radial burst sparks
    final sparkPaint = Paint()
      ..color = color.withValues(alpha: 0.92 * fade)
      ..style = PaintingStyle.fill;

    for (var i = 0; i < _sparkCount; i++) {
      final angle = (-math.pi * 0.85) + (i * (math.pi * 1.7 / (_sparkCount - 1)));
      final dist = (size.height * 0.45) + 22.0 * eased;
      final dx = center.dx + math.cos(angle) * dist;
      final dy = center.dy + math.sin(angle) * dist - 4.0 * eased;
      final dotRadius = (2.6 - 1.4 * eased).clamp(0.8, 3.0);
      canvas.drawCircle(Offset(dx, dy), dotRadius, sparkPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _ReactionBurstPainter oldDelegate) {
    return oldDelegate.progress != progress || oldDelegate.color != color;
  }
}
