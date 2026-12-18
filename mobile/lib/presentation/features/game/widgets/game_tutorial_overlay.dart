import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons/lucide_icons.dart';

import 'package:daily_drop/core/theme/app_theme.dart';
import 'package:daily_drop/core/utils/size_config.dart';

/// Interactive first-time gesture tutorial explaining:
/// 1) Drag the falling drop down into the crystal glass to CATCH Real News.
/// 2) Slice across the drop (Fruit Ninja style) to BURST Fake Myths.
/// 3) Don't let the drop reach the glass untouched — that counts as a miss!
class GameTutorialOverlay extends StatelessWidget {
  const GameTutorialOverlay({
    super.key,
    required this.onDismiss,
  });

  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: const Color(0xFF050C1B).withValues(alpha: 0.96),
      padding: EdgeInsets.all(SizeConfig.r(20)),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'HOW TO PLAY',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: SizeConfig.sp(11.5),
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.0,
                  color: const Color(0xFF7DD3FC),
                ),
              ),
              GestureDetector(
                onTap: onDismiss,
                child: Container(
                  width: SizeConfig.r(30),
                  height: SizeConfig.r(30),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.10),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    LucideIcons.x,
                    size: SizeConfig.r(15),
                    color: Colors.white,
                  ),
                ),
              ),
            ],
          ),
          const Spacer(),
          Text(
            'Slice Myths.\nDrag Real Drops In.',
            textAlign: TextAlign.center,
            style: AppFonts.display(
              size: SizeConfig.sp(24),
              weight: FontWeight.w900,
              color: Colors.white,
            ),
          ),
          SizeConfig.verticalSpacer(2.2),
          _GestureStepCard(
            accent: const Color(0xFF34D399),
            icon: Icons.south_rounded,
            title: 'Drag Down into Glass → Catch',
            description:
                'Real headline? Grab the falling drop and pull it straight down into the crystal glass before it hits!',
          ),
          SizeConfig.verticalSpacer(1.3),
          _GestureStepCard(
            accent: const Color(0xFFF472B6),
            icon: Icons.content_cut_rounded,
            title: 'Fruit-Ninja Slice ↔ Burst',
            description:
                'Fake myth? Slash right across the falling droplet sideways to slice & burst it in mid-air!',
          ),
          SizeConfig.verticalSpacer(1.3),
          _GestureStepCard(
            accent: const Color(0xFFFB923C),
            icon: Icons.timer_outlined,
            title: 'Act Before It Reaches Glass',
            description:
                'Drops fall automatically — if a drop hits the glass untouched, you miss it!',
          ),
          SizeConfig.verticalSpacer(1.4),
          Text(
            '+5 XP daily complete · +1 XP all correct · -2 XP missed day',
            textAlign: TextAlign.center,
            style: GoogleFonts.plusJakartaSans(
              fontSize: SizeConfig.sp(10.8),
              fontWeight: FontWeight.w600,
              color: const Color(0xFF93C5FD),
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
    return Container(
      padding: EdgeInsets.all(SizeConfig.r(13)),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.11),
        borderRadius: BorderRadius.circular(SizeConfig.r(18)),
        border: Border.all(color: accent.withValues(alpha: 0.42)),
      ),
      child: Row(
        children: [
          Container(
            width: SizeConfig.r(42),
            height: SizeConfig.r(42),
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.20),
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
                    color: Colors.white,
                  ),
                ),
                SizedBox(height: SizeConfig.h(2.5)),
                Text(
                  description,
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: SizeConfig.sp(11.2),
                    height: 1.38,
                    color: Colors.white.withValues(alpha: 0.8),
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
