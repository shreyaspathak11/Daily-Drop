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

class _EyeBox {
  const _EyeBox({
    required this.cx,
    required this.cy,
    required this.w,
    required this.h,
  });

  final double cx;
  final double cy;
  final double w;
  final double h;
}

class _RankVisual {
  const _RankVisual({
    required this.auraColors,
    required this.lidTop,
    required this.lidBottom,
    required this.lashColor,
    required this.tagline,
    required this.eyes,
  });

  final List<Color> auraColors;
  final Color lidTop;
  final Color lidBottom;
  final Color lashColor;
  final String tagline;
  final List<_EyeBox> eyes;
}

_RankVisual _visualForRank(String rankId) {
  switch (rankId) {
    case 'rainmaker':
      return const _RankVisual(
        auraColors: [
          Color(0xFF22D3EE),
          Color(0xFF3B82F6),
          Color(0xFF7DD3FC),
          Color(0xFF06B6D4),
          Color(0xFF22D3EE),
        ],
        lidTop: Color(0xFFBDE6F8),
        lidBottom: Color(0xFF8CCCEA),
        lashColor: Color(0xFF1F4260),
        tagline:
            'Joyful cloud bringer — turning daily habits into steady momentum.',
        eyes: [
          _EyeBox(cx: 0.386, cy: 0.442, w: 0.126, h: 0.116),
          _EyeBox(cx: 0.612, cy: 0.442, w: 0.126, h: 0.116),
        ],
      );
    case 'hailstorm':
      return const _RankVisual(
        auraColors: [
          Color(0xFF818CF8),
          Color(0xFF38BDF8),
          Color(0xFFE0F2FE),
          Color(0xFF6366F1),
          Color(0xFF818CF8),
        ],
        lidTop: Color(0xFF8FD8F8),
        lidBottom: Color(0xFF5CB5E3),
        lashColor: Color(0xFF144266),
        tagline:
            'Crystalline focus — sharp reflexes that freeze fake news cold.',
        eyes: [
          _EyeBox(cx: 0.385, cy: 0.430, w: 0.136, h: 0.108),
          _EyeBox(cx: 0.615, cy: 0.430, w: 0.136, h: 0.108),
        ],
      );
    case 'cloudburst':
      return const _RankVisual(
        auraColors: [
          Color(0xFFA855F7),
          Color(0xFFFACC15),
          Color(0xFF38BDF8),
          Color(0xFF7C3AED),
          Color(0xFFA855F7),
        ],
        lidTop: Color(0xFF8286CA),
        lidBottom: Color(0xFF5E62A6),
        lashColor: Color(0xFF242550),
        tagline:
            'Electric thunder-spirit — crackling with unstoppable daily streaks!',
        eyes: [
          _EyeBox(cx: 0.415, cy: 0.422, w: 0.112, h: 0.108),
          _EyeBox(cx: 0.585, cy: 0.422, w: 0.112, h: 0.108),
        ],
      );
    case 'hurricane':
      return const _RankVisual(
        auraColors: [
          Color(0xFFEC4899),
          Color(0xFFA855F7),
          Color(0xFFF59E0B),
          Color(0xFF22D3EE),
          Color(0xFFEC4899),
        ],
        lidTop: Color(0xFF8C78CA),
        lidBottom: Color(0xFF6953AA),
        lashColor: Color(0xFF2A1A52),
        tagline: 'Apex cosmic cyclone — the ultimate master of Daily Drop!',
        eyes: [
          _EyeBox(cx: 0.418, cy: 0.468, w: 0.112, h: 0.090),
          _EyeBox(cx: 0.576, cy: 0.460, w: 0.112, h: 0.090),
        ],
      );
    default:
      return const _RankVisual(
        auraColors: [
          Color(0xFF38BDF8),
          Color(0xFF67E8F9),
          Color(0xFFBAE6FD),
          Color(0xFF0284C7),
          Color(0xFF38BDF8),
        ],
        lidTop: Color(0xFF63CEF8),
        lidBottom: Color(0xFF3EB5E8),
        lashColor: Color(0xFF144D6D),
        tagline: 'Curious first drop — every legendary storm begins right here!',
        eyes: [
          _EyeBox(cx: 0.410, cy: 0.512, w: 0.106, h: 0.108),
          _EyeBox(cx: 0.590, cy: 0.512, w: 0.106, h: 0.108),
        ],
      );
  }
}

/// Evaluates natural periodic Pixar single + double eye-blink closure (0.0 = open, 1.0 = closed).
double _blinkClosureForPhase(double t) {
  double pulse(double start, double peak, double end) {
    if (t < start || t > end) return 0.0;
    if (t <= peak) {
      return ((t - start) / (peak - start)).clamp(0.0, 1.0);
    }
    return ((end - t) / (end - peak)).clamp(0.0, 1.0);
  }

  return math.max(
    pulse(0.39, 0.42, 0.45),
    math.max(
      pulse(0.81, 0.835, 0.86),
      pulse(0.90, 0.925, 0.95),
    ),
  );
}

/// Living animated 3D Storm Mascot avatar with gentle floating bob, blinking eyes,
/// tap-to-blink bounce, and spinning elemental aura.
class StormAvatar extends StatefulWidget {
  const StormAvatar({
    super.key,
    required this.rankId,
    required this.size,
    this.animate = true,
    this.blink = true,
    this.showAura = true,
  });

  final String rankId;
  final double size;
  final bool animate;
  final bool blink;
  final bool showAura;

  @override
  State<StormAvatar> createState() => _StormAvatarState();
}

class _StormAvatarState extends State<StormAvatar>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  bool _manualBlink = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 4200),
    );
    if (widget.animate || widget.blink) {
      _controller.repeat();
    }
  }

  @override
  void didUpdateWidget(covariant StormAvatar oldWidget) {
    super.didUpdateWidget(oldWidget);
    final needsLoop = widget.animate || widget.blink;
    if (needsLoop && !_controller.isAnimating) {
      _controller.repeat();
    } else if (!needsLoop && _controller.isAnimating) {
      _controller.stop();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _triggerManualBlink() {
    if (!widget.blink || widget.size < 42) return;
    setState(() => _manualBlink = true);
    Future<void>.delayed(const Duration(milliseconds: 200), () {
      if (mounted) setState(() => _manualBlink = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    final visual = _visualForRank(widget.rankId);
    final ringPad = math.max(2.2, widget.size * 0.055);
    final innerSize = math.max(8.0, widget.size - ringPad * 2);
    final shouldBlink = widget.blink && widget.size >= 42;

    Widget buildBody(double spinAngle, double blinkClose) {
      return GestureDetector(
        onTap: shouldBlink ? _triggerManualBlink : null,
        child: Container(
          width: widget.size,
          height: widget.size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            boxShadow: widget.showAura
                ? [
                    BoxShadow(
                      color: visual.auraColors.first.withValues(alpha: 0.45),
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
                      gradient: SweepGradient(colors: visual.auraColors),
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
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Image.asset(
                      stormAvatarAsset(widget.rankId),
                      fit: BoxFit.cover,
                      filterQuality: FilterQuality.medium,
                    ),
                    if (shouldBlink && blinkClose > 0.01)
                      ...visual.eyes.map((eye) {
                        final w = innerSize * eye.w;
                        final h = innerSize * eye.h;
                        return Positioned(
                          left: innerSize * eye.cx - w / 2,
                          top: innerSize * eye.cy - h / 2,
                          width: w,
                          height: h,
                          child: ClipOval(
                            child: Stack(
                              children: [
                                Align(
                                  alignment: Alignment.topCenter,
                                  child: FractionallySizedBox(
                                    widthFactor: 1.0,
                                    heightFactor: blinkClose.clamp(0.0, 1.0),
                                    child: Container(
                                      decoration: BoxDecoration(
                                        gradient: LinearGradient(
                                          begin: Alignment.topCenter,
                                          end: Alignment.bottomCenter,
                                          colors: [
                                            visual.lidTop,
                                            visual.lidBottom,
                                            visual.lashColor,
                                          ],
                                          stops: const [0.0, 0.82, 1.0],
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                                Align(
                                  alignment: Alignment.bottomCenter,
                                  child: FractionallySizedBox(
                                    widthFactor: 1.0,
                                    heightFactor:
                                        (blinkClose * 0.34).clamp(0.0, 1.0),
                                    child: Container(
                                      decoration: BoxDecoration(
                                        gradient: LinearGradient(
                                          begin: Alignment.bottomCenter,
                                          end: Alignment.topCenter,
                                          colors: [
                                            visual.lidBottom,
                                            visual.lidTop,
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      }),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    }

    if (!widget.animate && !shouldBlink) {
      return buildBody(0, 0);
    }

    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final t = _controller.value;
        final bobY = widget.animate ? math.sin(t * math.pi * 2) * 4.5 : 0.0;
        final spinAngle = widget.animate ? t * math.pi * 2 : 0.0;
        final blinkClose = _manualBlink
            ? 1.0
            : (shouldBlink ? _blinkClosureForPhase(t) : 0.0);
        return Transform.translate(
          offset: Offset(0, bobY),
          child: buildBody(spinAngle, blinkClose),
        );
      },
    );
  }
}

/// Interactive Storm Rank Avatar Showcase modal opened when tapping
/// Dewdrop / Rainmaker / Hailstorm / Cloudburst / Hurricane on the rank track.
class StormAvatarPreviewModal extends StatelessWidget {
  const StormAvatarPreviewModal({
    super.key,
    required this.selectedRank,
    required this.playerXp,
    required this.onSelectRank,
    required this.onClose,
  });

  final DropRankTier selectedRank;
  final int playerXp;
  final ValueChanged<DropRankTier> onSelectRank;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final isLight = palette.isLight;
    final isAmoled = palette.background == DailyDropColors.amoledBg;
    final visual = _visualForRank(selectedRank.id);
    final isUnlocked = playerXp >= selectedRank.minXp;
    final xpNeeded = (selectedRank.minXp - playerXp).clamp(0, 100000);

    return GestureDetector(
      onTap: onClose,
      child: Container(
        color: Colors.black.withValues(alpha: 0.62),
        padding: EdgeInsets.symmetric(horizontal: SizeConfig.w(20)),
        child: Center(
          child: GestureDetector(
            onTap: () {},
            child: Container(
              width: double.infinity,
              constraints: BoxConstraints(maxWidth: SizeConfig.w(330)),
              padding: EdgeInsets.all(SizeConfig.r(18)),
              decoration: BoxDecoration(
                color: isLight
                    ? Colors.white
                    : isAmoled
                        ? const Color(0xFF090B10)
                        : const Color(0xFF0D1C38),
                borderRadius: BorderRadius.circular(SizeConfig.r(26)),
                border: Border.all(
                  color: isLight
                      ? const Color(0xFFBAE6FD)
                      : const Color(0xFF38BDF8).withValues(alpha: 0.3),
                ),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Align(
                    alignment: Alignment.topRight,
                    child: GestureDetector(
                      onTap: onClose,
                      child: Container(
                        width: SizeConfig.r(28),
                        height: SizeConfig.r(28),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: isLight
                              ? const Color(0xFFF1F5F9)
                              : Colors.white.withValues(alpha: 0.1),
                        ),
                        child: Icon(
                          LucideIcons.x,
                          size: SizeConfig.r(14),
                          color: isLight
                              ? const Color(0xFF475569)
                              : Colors.white,
                        ),
                      ),
                    ),
                  ),
                  StormAvatar(
                    key: ValueKey(selectedRank.id),
                    rankId: selectedRank.id,
                    size: SizeConfig.r(124),
                    animate: true,
                    blink: true,
                    showAura: true,
                  ),
                  SizeConfig.verticalSpacer(1.2),
                  Container(
                    padding: EdgeInsets.symmetric(
                      horizontal: SizeConfig.w(11),
                      vertical: SizeConfig.h(4),
                    ),
                    decoration: BoxDecoration(
                      gradient: isUnlocked
                          ? LinearGradient(
                              colors: [
                                visual.auraColors.first,
                                visual.auraColors[1],
                              ],
                            )
                          : null,
                      color: isUnlocked
                          ? null
                          : (isLight
                              ? const Color(0xFFF1F5F9)
                              : Colors.white.withValues(alpha: 0.1)),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          isUnlocked ? LucideIcons.sparkles : LucideIcons.lock,
                          size: SizeConfig.r(11),
                          color: isUnlocked
                              ? const Color(0xFF04121F)
                              : (isLight
                                  ? const Color(0xFF475569)
                                  : Colors.white70),
                        ),
                        SizedBox(width: SizeConfig.w(4)),
                        Text(
                          isUnlocked
                              ? 'UNLOCKED · ${selectedRank.minXp} XP'
                              : '$xpNeeded XP MORE TO UNLOCK',
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: SizeConfig.sp(9.5),
                            fontWeight: FontWeight.w900,
                            letterSpacing: 0.4,
                            color: isUnlocked
                                ? const Color(0xFF04121F)
                                : (isLight
                                    ? const Color(0xFF475569)
                                    : Colors.white70),
                          ),
                        ),
                      ],
                    ),
                  ),
                  SizeConfig.verticalSpacer(0.8),
                  Text(
                    '${selectedRank.emoji} ${selectedRank.name}',
                    style: AppFonts.display(
                      size: SizeConfig.sp(20),
                      weight: FontWeight.w900,
                      color: isLight ? const Color(0xFF0F172A) : Colors.white,
                    ),
                  ),
                  SizeConfig.verticalSpacer(0.4),
                  Text(
                    visual.tagline,
                    textAlign: TextAlign.center,
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: SizeConfig.sp(11.6),
                      height: 1.4,
                      color: isLight
                          ? const Color(0xFF475569)
                          : Colors.white.withValues(alpha: 0.8),
                    ),
                  ),
                  SizeConfig.verticalSpacer(1.4),
                  Row(
                    children: DropGameEngine.tiers.map((tier) {
                      final active = tier.id == selectedRank.id;
                      return Expanded(
                        child: GestureDetector(
                          onTap: () => onSelectRank(tier),
                          child: Container(
                            margin: EdgeInsets.symmetric(
                              horizontal: SizeConfig.w(2.5),
                            ),
                            padding: EdgeInsets.symmetric(
                              vertical: SizeConfig.h(6),
                            ),
                            decoration: BoxDecoration(
                              color: active
                                  ? (isLight
                                      ? const Color(0xFFE0F2FE)
                                      : const Color(0xFF0EA5E9)
                                          .withValues(alpha: 0.22))
                                  : (isLight
                                      ? const Color(0xFFF8FAFC)
                                      : Colors.white.withValues(alpha: 0.05)),
                              borderRadius:
                                  BorderRadius.circular(SizeConfig.r(12)),
                              border: Border.all(
                                color: active
                                    ? const Color(0xFF38BDF8)
                                    : (isLight
                                        ? const Color(0xFFE2E8F0)
                                        : Colors.white.withValues(alpha: 0.1)),
                              ),
                            ),
                            child: Column(
                              children: [
                                StormAvatar(
                                  rankId: tier.id,
                                  size: SizeConfig.r(26),
                                  animate: false,
                                  blink: false,
                                  showAura: active,
                                ),
                                SizedBox(height: SizeConfig.h(3)),
                                Text(
                                  tier.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: GoogleFonts.plusJakartaSans(
                                    fontSize: SizeConfig.sp(8.0),
                                    fontWeight: FontWeight.w700,
                                    color: isLight
                                        ? const Color(0xFF0F172A)
                                        : Colors.white,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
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
    final auraColors = _visualForRank(widget.toRank.id).auraColors;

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
                      key: ValueKey(
                        _revealed ? widget.toRank.id : widget.fromRank.id,
                      ),
                      rankId: _revealed ? widget.toRank.id : widget.fromRank.id,
                      size: SizeConfig.r(128),
                      animate: _revealed,
                      blink: _revealed,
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
