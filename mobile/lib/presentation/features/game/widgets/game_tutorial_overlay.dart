import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons/lucide_icons.dart';

import 'package:daily_drop/core/theme/app_theme.dart';
import 'package:daily_drop/core/utils/size_config.dart';

/// Clean visual first-time gesture guide (zero text walls).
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
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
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
            'How to Play',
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
            title: 'Pull Down · Catch Real',
          ),
          SizeConfig.verticalSpacer(1.2),
          const _GestureStepCard(
            accent: Color(0xFF38BDF8),
            icon: Icons.waves_rounded,
            title: 'Swipe Across · Pop Myth',
          ),
          SizeConfig.verticalSpacer(1.2),
          const _GestureStepCard(
            accent: Color(0xFFFB923C),
            icon: Icons.timer_outlined,
            title: 'Act Before the Glass',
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
                  'Play',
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
  });

  final Color accent;
  final IconData icon;
  final String title;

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
            child: Text(
              title,
              style: GoogleFonts.plusJakartaSans(
                fontSize: SizeConfig.sp(14),
                fontWeight: FontWeight.w800,
                color: isLight ? const Color(0xFF0F172A) : Colors.white,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
