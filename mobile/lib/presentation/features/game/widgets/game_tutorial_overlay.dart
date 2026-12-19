import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons/lucide_icons.dart';

import 'package:daily_drop/core/theme/app_theme.dart';
import 'package:daily_drop/core/utils/size_config.dart';

/// Daily Drop's Catch the Drop interactive first-time tutorial:
/// 1) Pull real news drops down into the Crystal Glass to CATCH.
/// 2) Swipe across fake drops sideways to POP & BURST them into water mist.
/// 3) Act before the falling drop hits the glass untouched!
class GameTutorialOverlay extends StatelessWidget {
  const GameTutorialOverlay({
    super.key,
    required this.onDismiss,
  });

  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final isLight = palette.isLight;
    final isAmoled = palette.background == DailyDropColors.amoledBg;

    return Container(
      color: isLight
          ? const Color(0xFFF0F9FF).withValues(alpha: 0.97)
          : isAmoled
              ? DailyDropColors.amoledBg.withValues(alpha: 0.97)
              : const Color(0xFF050C1B).withValues(alpha: 0.96),
      padding: EdgeInsets.all(SizeConfig.r(20)),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'DAILY DROP · CATCH THE DROP',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: SizeConfig.sp(11),
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.0,
                  color: isLight
                      ? const Color(0xFF0284C7)
                      : const Color(0xFF7DD3FC),
                ),
              ),
              GestureDetector(
                onTap: onDismiss,
                child: Container(
                  width: SizeConfig.r(30),
                  height: SizeConfig.r(30),
                  decoration: BoxDecoration(
                    color: isLight
                        ? const Color(0xFFE2E8F0)
                        : Colors.white.withValues(alpha: 0.10),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    LucideIcons.x,
                    size: SizeConfig.r(15),
                    color: isLight ? const Color(0xFF334155) : Colors.white,
                  ),
                ),
              ),
            ],
          ),
          const Spacer(),
          Text(
            'Pull Real Drops In.\nPop Fake Drops Away.',
            textAlign: TextAlign.center,
            style: AppFonts.display(
              size: SizeConfig.sp(24),
              weight: FontWeight.w900,
              color: isLight ? const Color(0xFF0F172A) : Colors.white,
            ),
          ),
          SizeConfig.verticalSpacer(2.2),
          const _GestureStepCard(
            accent: Color(0xFF34D399),
            icon: Icons.south_rounded,
            title: 'Pull Down into Glass → Catch',
            description:
                'Real news? Pull the falling drop straight down into the crystal glass before it reaches the rim!',
          ),
          SizeConfig.verticalSpacer(1.3),
          const _GestureStepCard(
            accent: Color(0xFF38BDF8),
            icon: Icons.waves_rounded,
            title: 'Swipe Across Drop → Pop & Burst',
            description:
                'Fake myth? Swipe cleanly across the falling droplet to pop it into a sparkling water-mist ripple!',
          ),
          SizeConfig.verticalSpacer(1.3),
          const _GestureStepCard(
            accent: Color(0xFFFB923C),
            icon: Icons.timer_outlined,
            title: 'Beat the Drop Speed',
            description:
                'Each drop falls faster than the last — if it hits the glass untouched, you miss it!',
          ),
          SizeConfig.verticalSpacer(1.4),
          Text(
            '+5 XP daily complete · +1 XP all correct · -2 XP missed day',
            textAlign: TextAlign.center,
            style: GoogleFonts.plusJakartaSans(
              fontSize: SizeConfig.sp(10.8),
              fontWeight: FontWeight.w600,
              color: isLight
                  ? const Color(0xFF0369A1)
                  : const Color(0xFF93C5FD),
            ),
          ),
          const Spacer(),
          SizedBox(
            width: double.infinity,
            child: GestureDetector(
              onTap: onDismiss,
              child: Container(
                padding: EdgeInsets.symmetric(vertical: SizeConfig.h(14)),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF34D399), Color(0xFF0EA5E9)],
                  ),
                  borderRadius: BorderRadius.circular(999),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF10B981).withValues(alpha: 0.36),
                      blurRadius: 16,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                alignment: Alignment.center,
                child: Text(
                  'Got it — Let\'s Play!',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: SizeConfig.sp(14.5),
                    fontWeight: FontWeight.w800,
                    color: const Color(0xFF04121F),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _GestureStepCard extends StatelessWidget {
  const _GestureStepCard({
    required this.accent,
    required this.icon,
    required this.title,
    required this.description,
  });

  final Color accent;
  final IconData icon;
  final String title;
  final String description;

  @override
  Widget build(BuildContext context) {
    final isLight = context.palette.isLight;
    return Container(
      padding: EdgeInsets.all(SizeConfig.r(13)),
      decoration: BoxDecoration(
        color: isLight
            ? Colors.white.withValues(alpha: 0.90)
            : accent.withValues(alpha: 0.11),
        borderRadius: BorderRadius.circular(SizeConfig.r(18)),
        border: Border.all(
          color: accent.withValues(alpha: isLight ? 0.38 : 0.42),
        ),
      ),
      child: Row(
        children: [
          Container(
            width: SizeConfig.r(42),
            height: SizeConfig.r(42),
            decoration: BoxDecoration(
              color: accent.withValues(alpha: isLight ? 0.16 : 0.20),
              borderRadius: BorderRadius.circular(SizeConfig.r(13)),
            ),
            child: Icon(icon, size: SizeConfig.r(21), color: accent),
          ),
          SizedBox(width: SizeConfig.w(12)),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: SizeConfig.sp(13),
                    fontWeight: FontWeight.w800,
                    color: isLight ? const Color(0xFF0F172A) : Colors.white,
                  ),
                ),
                SizedBox(height: SizeConfig.h(2.5)),
                Text(
                  description,
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: SizeConfig.sp(11.2),
                    height: 1.38,
                    color: isLight
                        ? const Color(0xFF475569)
                        : Colors.white.withValues(alpha: 0.8),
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
