import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons/lucide_icons.dart';

import 'package:daily_drop/core/theme/app_theme.dart';
import 'package:daily_drop/core/utils/size_config.dart';
import 'package:daily_drop/domain/entities/game_entity.dart';

String stormAvatarAsset(String rankId) {
  switch (rankId) {
    case 'rainmaker':
      return 'assets/images/ranks/rainmaker.jpg';
    case 'hailstorm':
      return 'assets/images/ranks/hailstorm.jpg';
    case 'cloudburst':
      return 'assets/images/ranks/cloudburst.jpg';
    case 'hurricane':
      return 'assets/images/ranks/hurricane.jpg';
    default:
      return 'assets/images/ranks/dewdrop.jpg';
  }
}

String stormIdentitySentence({
  required DropRankProgress rankInfo,
  required int totalXp,
}) {
  final next = rankInfo.next;
  if (next == null) {
    return 'You are a legendary ${rankInfo.current.name} with $totalXp XP — keep playing daily to defend your storm!';
  }
  return 'You are a ${rankInfo.current.name} with $totalXp XP. Keep playing daily to become ${next.name} with ${rankInfo.xpToNext} XP more!';
}

List<Color> _auraColorsForRank(String rankId) {
  switch (rankId) {
    case 'rainmaker':
      return const [
        Color(0xFF22D3EE),
        Color(0xFF3B82F6),
        Color(0xFF7DD3FC),
        Color(0xFF06B6D4),
        Color(0xFF22D3EE),
      ];
    case 'hailstorm':
      return const [
        Color(0xFF818CF8),
        Color(0xFF38BDF8),
        Color(0xFFE0F2FE),
        Color(0xFF6366F1),
        Color(0xFF818CF8),
      ];
    case 'cloudburst':
      return const [
        Color(0xFFA855F7),
        Color(0xFFFACC15),
        Color(0xFF38BDF8),
        Color(0xFF7C3AED),
        Color(0xFFA855F7),
      ];
    case 'hurricane':
      return const [
        Color(0xFFEC4899),
        Color(0xFFA855F7),
        Color(0xFFF59E0B),
        Color(0xFF22D3EE),
        Color(0xFFEC4899),
      ];
    default:
      return const [
        Color(0xFF38BDF8),
        Color(0xFF67E8F9),
        Color(0xFFBAE6FD),
        Color(0xFF0284C7),
        Color(0xFF38BDF8),
      ];
  }
}

/// Living animated 3D Storm Mascot avatar with gentle floating bob and spinning elemental aura.
class StormAvatar extends StatefulWidget {
  const StormAvatar({
    super.key,
    required this.rankId,
    required this.size,
    this.animate = true,
    this.showAura = true,
  });

  final String rankId;
  final double size;
  final bool animate;
  final bool showAura;

  @override
  State<StormAvatar> createState() => _StormAvatarState();
}

class _StormAvatarState extends State<StormAvatar>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 3600),
    );
    if (widget.animate) {
      _controller.repeat();
    }
  }

  @override
  void didUpdateWidget(covariant StormAvatar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.animate && !_controller.isAnimating) {
      _controller.repeat();
    } else if (!widget.animate && _controller.isAnimating) {
      _controller.stop();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final auraColors = _auraColorsForRank(widget.rankId);
    final ringPad = math.max(2.2, widget.size * 0.055);
    final innerSize = math.max(8.0, widget.size - ringPad * 2);

    Widget buildStaticBody(double spinAngle) {
      return Container(
        width: widget.size,
        height: widget.size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          boxShadow: widget.showAura
              ? [
                  BoxShadow(
                    color: auraColors.first.withValues(alpha: 0.45),
                    blurRadius: widget.size * 0.28,
                    spreadRadius: 1,
                  ),
                ]
              : null,
        ),
        child: Stack(
          alignment: Alignment.center,
          children: [
            if (widget.showAura)
              Transform.rotate(
                angle: spinAngle,
                child: Container(
                  width: widget.size,
                  height: widget.size,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: SweepGradient(colors: auraColors),
                  ),
                ),
              ),
            Container(
              width: innerSize,
              height: innerSize,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: const Color(0xFF081224),
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.28),
                  width: 1,
                ),
              ),
              clipBehavior: Clip.antiAlias,
              child: Image.asset(
                stormAvatarAsset(widget.rankId),
                fit: BoxFit.cover,
                filterQuality: FilterQuality.medium,
              ),
            ),
          ],
        ),
      );
    }

    if (!widget.animate) {
      return buildStaticBody(0);
    }

    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final t = _controller.value;
        final bobY = math.sin(t * math.pi * 2) * 4.5;
        final spinAngle = t * math.pi * 2;
        return Transform.translate(
          offset: Offset(0, bobY),
          child: buildStaticBody(spinAngle),
        );
      },
    );
  }
}

/// Full-screen Storm Evolution Celebration when crossing a new XP rank threshold.
class StormEvolutionOverlay extends StatefulWidget {
  const StormEvolutionOverlay({
    super.key,
    required this.fromRank,
    required this.toRank,
    required this.newXp,
    required this.onDismiss,
  });

  final DropRankTier fromRank;
  final DropRankTier toRank;
  final int newXp;
  final VoidCallback onDismiss;

  @override
  State<StormEvolutionOverlay> createState() => _StormEvolutionOverlayState();
}

class _StormEvolutionOverlayState extends State<StormEvolutionOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulseCtrl;
  bool _revealed = false;

  @override
  void initState() {
    super.initState();
    _pulseCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1600),
    )..repeat();
    Future<void>.delayed(const Duration(milliseconds: 650), () {
      if (mounted) {
        setState(() => _revealed = true);
      }
    });
  }

  @override
  void dispose() {
    _pulseCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final isLight = palette.isLight;
    final isAmoled = palette.background == DailyDropColors.amoledBg;
    final auraColors = _auraColorsForRank(widget.toRank.id);

    return Container(
      color: isLight
          ? const Color(0xFFF0F9FF).withValues(alpha: 0.96)
          : isAmoled
              ? Colors.black.withValues(alpha: 0.96)
              : const Color(0xFF050C1B).withValues(alpha: 0.95),
      padding: EdgeInsets.symmetric(horizontal: SizeConfig.w(24)),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: SizeConfig.r(180),
              height: SizeConfig.r(180),
              child: Stack(
                alignment: Alignment.center,
                children: [
                  AnimatedBuilder(
                    animation: _pulseCtrl,
                    builder: (_, __) {
                      final t = _pulseCtrl.value;
                      return Container(
                        width: SizeConfig.r(110 + t * 70),
                        height: SizeConfig.r(110 + t * 70),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: auraColors.first.withValues(
                              alpha: (1 - t) * 0.65,
                            ),
                            width: 2.2,
                          ),
                        ),
                      );
                    },
                  ),
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 520),
                    switchInCurve: Curves.elasticOut,
                    transitionBuilder: (child, anim) => ScaleTransition(
                      scale: anim,
                      child: FadeTransition(opacity: anim, child: child),
                    ),
                    child: StormAvatar(
                      key: ValueKey(_revealed ? widget.toRank.id : widget.fromRank.id),
                      rankId: _revealed ? widget.toRank.id : widget.fromRank.id,
                      size: SizeConfig.r(128),
                      animate: _revealed,
                      showAura: true,
                    ),
                  ),
                ],
              ),
            ),
            SizeConfig.verticalSpacer(1.6),
            Container(
              padding: EdgeInsets.symmetric(
                horizontal: SizeConfig.w(14),
                vertical: SizeConfig.h(5),
              ),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [auraColors.first, auraColors[1]],
                ),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    LucideIcons.sparkles,
                    size: SizeConfig.r(13),
                    color: const Color(0xFF04121F),
                  ),
                  SizedBox(width: SizeConfig.w(5)),
                  Text(
                    'STORM EVOLVED!',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: SizeConfig.sp(10.5),
                      fontWeight: FontWeight.w900,
                      letterSpacing: 0.7,
                      color: const Color(0xFF04121F),
                    ),
                  ),
                ],
              ),
            ),
            SizeConfig.verticalSpacer(1.2),
            Text(
              '${widget.fromRank.name} → ${widget.toRank.name}',
              textAlign: TextAlign.center,
              style: AppFonts.display(
                size: SizeConfig.sp(25),
                weight: FontWeight.w900,
                color: isLight ? const Color(0xFF0F172A) : Colors.white,
              ),
            ),
            SizeConfig.verticalSpacer(0.8),
            Text(
              'You reached ${widget.newXp} XP and unlocked your ${widget.toRank.name} avatar! Keep playing daily to grow all the way into a Hurricane.',
              textAlign: TextAlign.center,
              style: GoogleFonts.plusJakartaSans(
                fontSize: SizeConfig.sp(12.5),
                height: 1.45,
                color: isLight
                    ? const Color(0xFF475569)
                    : Colors.white.withValues(alpha: 0.8),
              ),
            ),
            SizeConfig.verticalSpacer(2.4),
            SizedBox(
              width: SizeConfig.w(240),
              child: GestureDetector(
                onTap: widget.onDismiss,
                child: Container(
                  padding: EdgeInsets.symmetric(vertical: SizeConfig.h(13)),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFF34D399), Color(0xFF0EA5E9)],
                    ),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    'Awesome! Continue',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: SizeConfig.sp(14),
                      fontWeight: FontWeight.w800,
                      color: const Color(0xFF04121F),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

