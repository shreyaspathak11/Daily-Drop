import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons/lucide_icons.dart';

import 'package:daily_drop/core/animations/motion_curves.dart';
import 'package:daily_drop/core/theme/app_theme.dart';
import 'package:daily_drop/core/utils/size_config.dart';

Future<void> showNavigationGuideSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => const _NavigationGuideSheet(),
  );
}

class _NavigationGuideSheet extends StatefulWidget {
  const _NavigationGuideSheet();

  @override
  State<_NavigationGuideSheet> createState() => _NavigationGuideSheetState();
}

class _NavigationGuideSheetState extends State<_NavigationGuideSheet> {
  static const int _totalSteps = 3;
  int _step = 0;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final isAmoled = palette.background == DailyDropColors.amoledBg;
    final isLast = _step == _totalSteps - 1;

    return SafeArea(
      child: Container(
        margin: EdgeInsets.all(SizeConfig.r(12)),
        decoration: BoxDecoration(
          color: isAmoled ? DailyDropColors.amoledBg : palette.background,
          borderRadius: BorderRadius.circular(SizeConfig.r(28)),
          border: Border.all(color: palette.border),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(SizeConfig.r(28)),
          child: Stack(
            children: [
              if (!isAmoled)
                Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  height: SizeConfig.h(95),
                  child: IgnorePointer(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            palette.accent.withValues(alpha: 0.14),
                            Colors.transparent,
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              Padding(
                padding: EdgeInsets.fromLTRB(
                  SizeConfig.w(18),
                  SizeConfig.h(16),
                  SizeConfig.w(18),
                  SizeConfig.h(16),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Header row: Brand pill + step dots + close
                    Row(
                      children: [
                        Container(
                          width: SizeConfig.r(28),
                          height: SizeConfig.r(28),
                          decoration: BoxDecoration(
                            gradient: DailyDropColors.brandGradient,
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            LucideIcons.droplets,
                            size: SizeConfig.r(15),
                            color: Colors.white,
                          ),
                        ),
                        SizedBox(width: SizeConfig.w(8)),
                        Text(
                          'Daily Drop',
                          style: AppFonts.display(
                            size: SizeConfig.sp(13.5),
                            weight: FontWeight.w800,
                            color: palette.textPrimary,
                          ),
                        ),
                        const Spacer(),
                        Row(
                          children: List.generate(_totalSteps, (idx) {
                            final active = _step == idx;
                            return GestureDetector(
                              onTap: () {
                                MotionCurves.tapTick();
                                setState(() => _step = idx);
                              },
                              child: AnimatedContainer(
                                duration: MotionCurves.fast,
                                margin: EdgeInsets.symmetric(
                                  horizontal: SizeConfig.w(3),
                                ),
                                height: SizeConfig.h(6),
                                width: SizeConfig.w(active ? 22 : 6),
                                decoration: BoxDecoration(
                                  color: active
                                      ? palette.accent
                                      : palette.border,
                                  borderRadius: BorderRadius.circular(999),
                                ),
                              ),
                            );
                          }),
                        ),
                        const Spacer(),
                        GestureDetector(
                          onTap: () => Navigator.of(context).pop(),
                          child: Container(
                            width: SizeConfig.r(28),
                            height: SizeConfig.r(28),
                            decoration: BoxDecoration(
                              color: palette.surface,
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              LucideIcons.x,
                              size: SizeConfig.r(15),
                              color: palette.textMuted,
                            ),
                          ),
                        ),
                      ],
                    ),

                    SizedBox(height: SizeConfig.h(18)),

                    // Step Body
                    AnimatedSwitcher(
                      duration: const Duration(milliseconds: 220),
                      child: switch (_step) {
                        0 => _StepGestures(key: const ValueKey(0)),
                        1 => _StepRituals(key: const ValueKey(1)),
                        _ => _StepSpace(key: const ValueKey(2)),
                      },
                    ),

                    SizedBox(height: SizeConfig.h(18)),

                    // Footer: Back/Skip + Next/Start Reading
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        TextButton(
                          onPressed: () {
                            MotionCurves.tapTick();
                            if (_step > 0) {
                              setState(() => _step--);
                            } else {
                              Navigator.of(context).pop();
                            }
                          },
                          child: Text(
                            _step > 0 ? 'Back' : 'Skip',
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: SizeConfig.sp(12.5),
                              fontWeight: FontWeight.w700,
                              color: palette.textMuted,
                            ),
                          ),
                        ),
                        GestureDetector(
                          onTap: () {
                            MotionCurves.impactLight();
                            if (isLast) {
                              Navigator.of(context).pop();
                            } else {
                              setState(() => _step++);
                            }
                          },
                          child: Container(
                            padding: EdgeInsets.symmetric(
                              horizontal: SizeConfig.w(22),
                              vertical: SizeConfig.h(11),
                            ),
                            decoration: BoxDecoration(
                              color: palette.isLight
                                  ? const Color(0xFF0F172A)
                                  : null,
                              gradient: palette.isLight
                                  ? null
                                  : const LinearGradient(
                                      colors: [
                                        Color(0xFF6366F1),
                                        Color(0xFF38BDF8),
                                      ],
                                    ),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  isLast ? 'Start Reading' : 'Next',
                                  style: GoogleFonts.plusJakartaSans(
                                    fontSize: SizeConfig.sp(12.5),
                                    fontWeight: FontWeight.w800,
                                    color: palette.isLight
                                        ? Colors.white
                                        : const Color(0xFF04121F),
                                  ),
                                ),
                                if (!isLast) ...[
                                  SizedBox(width: SizeConfig.w(5)),
                                  Icon(
                                    LucideIcons.arrowRight,
                                    size: SizeConfig.r(14),
                                    color: palette.isLight
                                        ? Colors.white
                                        : const Color(0xFF04121F),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StepGestures extends StatelessWidget {
  const _StepGestures({super.key});

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'GESTURES & FEED',
          style: AppFonts.label(
            size: SizeConfig.sp(10.5),
            weight: FontWeight.w800,
            color: palette.accent,
            letterSpacing: 1.0,
          ),
        ),
        SizedBox(height: SizeConfig.h(4)),
        Text(
          'Read & react effortlessly',
          style: AppFonts.display(
            size: SizeConfig.sp(20),
            weight: FontWeight.w800,
            color: palette.textPrimary,
          ),
        ),
        SizedBox(height: SizeConfig.h(4)),
        Text(
          'Every story is distilled into 3 crisp points. Use quick gestures to tune your feed.',
          style: AppFonts.body(
            size: SizeConfig.sp(12.2),
            height: 1.45,
            color: palette.textMuted,
          ),
        ),
        SizedBox(height: SizeConfig.h(14)),
        Row(
          children: [
            Expanded(
              child: _GestureTile(
                emoji: '👍',
                badge: '2× Tap',
                badgeColor: palette.accent,
                title: 'Double-tap Like',
                subtitle: 'See more stories like this.',
              ),
            ),
            SizedBox(width: SizeConfig.w(10)),
            Expanded(
              child: _GestureTile(
                emoji: '👎',
                badge: '3× Tap',
                badgeColor: DailyDropColors.coralRose,
                title: 'Triple-tap Dislike',
                subtitle: 'Private — show less like this.',
              ),
            ),
          ],
        ),
        SizedBox(height: SizeConfig.h(10)),
        Container(
          padding: EdgeInsets.all(SizeConfig.r(12)),
          decoration: BoxDecoration(
            color: palette.surface,
            borderRadius: BorderRadius.circular(SizeConfig.r(18)),
            border: Border.all(color: palette.border),
          ),
          child: Row(
            children: [
              Container(
                width: SizeConfig.r(34),
                height: SizeConfig.r(34),
                decoration: BoxDecoration(
                  color: palette.accentSoft,
                  borderRadius: BorderRadius.circular(SizeConfig.r(11)),
                ),
                child: Icon(
                  LucideIcons.messageSquare,
                  size: SizeConfig.r(16),
                  color: palette.accent,
                ),
              ),
              SizedBox(width: SizeConfig.w(11)),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Slide-up Comments',
                      style: AppFonts.label(
                        size: SizeConfig.sp(12),
                        weight: FontWeight.w700,
                        color: palette.textPrimary,
                      ),
                    ),
                    SizedBox(height: SizeConfig.h(2)),
                    Text(
                      'Tap Add comment to like comments & reply without leaving the feed.',
                      style: AppFonts.body(
                        size: SizeConfig.sp(11.2),
                        height: 1.35,
                        color: palette.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _GestureTile extends StatelessWidget {
  const _GestureTile({
    required this.emoji,
    required this.badge,
    required this.badgeColor,
    required this.title,
    required this.subtitle,
  });

  final String emoji;
  final String badge;
  final Color badgeColor;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return Container(
      padding: EdgeInsets.all(SizeConfig.r(13)),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(SizeConfig.r(18)),
        border: Border.all(color: palette.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(emoji, style: TextStyle(fontSize: SizeConfig.sp(22))),
              Container(
                padding: EdgeInsets.symmetric(
                  horizontal: SizeConfig.w(8),
                  vertical: SizeConfig.h(3),
                ),
                decoration: BoxDecoration(
                  color: badgeColor.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  badge,
                  style: AppFonts.label(
                    size: SizeConfig.sp(9.8),
                    weight: FontWeight.w800,
                    color: badgeColor,
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: SizeConfig.h(9)),
          Text(
            title,
            style: AppFonts.label(
              size: SizeConfig.sp(12),
              weight: FontWeight.w800,
              color: palette.textPrimary,
            ),
          ),
          SizedBox(height: SizeConfig.h(3)),
          Text(
            subtitle,
            style: AppFonts.body(
              size: SizeConfig.sp(10.8),
              height: 1.35,
              color: palette.textMuted,
            ),
          ),
        ],
      ),
    );
  }
}

class _StepRituals extends StatelessWidget {
  const _StepRituals({super.key});

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'DAILY RITUALS',
          style: AppFonts.label(
            size: SizeConfig.sp(10.5),
            weight: FontWeight.w800,
            color: palette.accent,
            letterSpacing: 1.0,
          ),
        ),
        SizedBox(height: SizeConfig.h(4)),
        Text(
          'Listen & play in 60 seconds',
          style: AppFonts.display(
            size: SizeConfig.sp(20),
            weight: FontWeight.w800,
            color: palette.textPrimary,
          ),
        ),
        SizedBox(height: SizeConfig.h(4)),
        Text(
          'Both sit right at the top-left of your screen whenever you want a quick break.',
          style: AppFonts.body(
            size: SizeConfig.sp(12.2),
            height: 1.45,
            color: palette.textMuted,
          ),
        ),
        SizedBox(height: SizeConfig.h(14)),
        _RitualCard(
          gradient: const [
            Color(0xFF6366F1),
            Color(0xFF38BDF8),
            Color(0xFFEC4899),
          ],
          icon: LucideIcons.headphones,
          iconColor: Colors.white,
          title: 'Daily Audio Briefing',
          description:
              'Stream today\'s Top 5 stories hands-free with live synced lyrics, cached locally for instant replay.',
        ),
        SizedBox(height: SizeConfig.h(10)),
        const _RitualCard(
          gradient: [Color(0xFF0EA5E9), Color(0xFF22D3EE), Color(0xFF34D399)],
          icon: LucideIcons.gamepad2,
          iconColor: Color(0xFF04121F),
          title: 'Catch the Drop',
          description:
              'Pull real news into the glass and pop fake myths. Earn +5 XP daily, keep your streak, and climb the Top 10 leaderboard.',
        ),
      ],
    );
  }
}

class _RitualCard extends StatelessWidget {
  const _RitualCard({
    required this.gradient,
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.description,
  });

  final List<Color> gradient;
  final IconData icon;
  final Color iconColor;
  final String title;
  final String description;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return Container(
      padding: EdgeInsets.all(SizeConfig.r(13)),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(SizeConfig.r(18)),
        border: Border.all(color: palette.border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: SizeConfig.r(38),
            height: SizeConfig.r(38),
            decoration: BoxDecoration(
              gradient: LinearGradient(colors: gradient),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: SizeConfig.r(18), color: iconColor),
          ),
          SizedBox(width: SizeConfig.w(12)),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: AppFonts.label(
                    size: SizeConfig.sp(12.5),
                    weight: FontWeight.w800,
                    color: palette.textPrimary,
                  ),
                ),
                SizedBox(height: SizeConfig.h(3)),
                Text(
                  description,
                  style: AppFonts.body(
                    size: SizeConfig.sp(11.3),
                    height: 1.42,
                    color: palette.textMuted,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _StepSpace extends StatelessWidget {
  const _StepSpace({super.key});

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'YOUR SPACE',
          style: AppFonts.label(
            size: SizeConfig.sp(10.5),
            weight: FontWeight.w800,
            color: palette.accent,
            letterSpacing: 1.0,
          ),
        ),
        SizedBox(height: SizeConfig.h(4)),
        Text(
          'Save, share & stay private',
          style: AppFonts.display(
            size: SizeConfig.sp(20),
            weight: FontWeight.w800,
            color: palette.textPrimary,
          ),
        ),
        SizedBox(height: SizeConfig.h(12)),
        for (final row in const [
          (
            LucideIcons.bookmark,
            'Saved Vault',
            'Bookmark stories for offline reading & quick search.'
          ),
          (
            LucideIcons.plus,
            'Drop a Link',
            'Share any AI or tech link and our AI distills it.'
          ),
          (
            LucideIcons.activity,
            'Activity Pulse',
            'Tap any event to jump straight to that story on Home.'
          ),
        ])
          Container(
            margin: EdgeInsets.only(bottom: SizeConfig.h(8)),
            padding: EdgeInsets.symmetric(
              horizontal: SizeConfig.w(12),
              vertical: SizeConfig.h(10),
            ),
            decoration: BoxDecoration(
              color: palette.surface,
              borderRadius: BorderRadius.circular(SizeConfig.r(16)),
              border: Border.all(color: palette.border),
            ),
            child: Row(
              children: [
                Container(
                  width: SizeConfig.r(30),
                  height: SizeConfig.r(30),
                  decoration: BoxDecoration(
                    color: palette.accentSoft,
                    borderRadius: BorderRadius.circular(SizeConfig.r(10)),
                  ),
                  child: Icon(
                    row.$1,
                    size: SizeConfig.r(15),
                    color: palette.accent,
                  ),
                ),
                SizedBox(width: SizeConfig.w(11)),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        row.$2,
                        style: AppFonts.label(
                          size: SizeConfig.sp(12),
                          weight: FontWeight.w700,
                          color: palette.textPrimary,
                        ),
                      ),
                      Text(
                        row.$3,
                        style: AppFonts.body(
                          size: SizeConfig.sp(11),
                          color: palette.textMuted,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        Container(
          padding: EdgeInsets.symmetric(
            horizontal: SizeConfig.w(12),
            vertical: SizeConfig.h(10),
          ),
          decoration: BoxDecoration(
            color: DailyDropColors.signalGreen.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(SizeConfig.r(16)),
            border: Border.all(
              color: DailyDropColors.signalGreen.withValues(alpha: 0.3),
            ),
          ),
          child: Row(
            children: [
              Icon(
                LucideIcons.shieldCheck,
                size: SizeConfig.r(16),
                color: DailyDropColors.signalGreen,
              ),
              SizedBox(width: SizeConfig.w(9)),
              Expanded(
                child: Text(
                  'Your email & 👎 signals stay private. Zero ads — delete your account anytime in Settings.',
                  style: AppFonts.body(
                    size: SizeConfig.sp(11),
                    height: 1.4,
                    color: palette.textSecondary,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
