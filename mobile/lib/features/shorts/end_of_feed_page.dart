import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons/lucide_icons.dart';

import 'package:daily_drop/core/animations/motion_curves.dart';
import 'package:daily_drop/core/theme/app_theme.dart';

class EndOfFeedPage extends StatelessWidget {
  const EndOfFeedPage({
    super.key,
    required this.onGoToTop,
    required this.onCheckNewDrops,
    this.isRefreshing = false,
  });

  final VoidCallback onGoToTop;
  final VoidCallback onCheckNewDrops;
  final bool isRefreshing;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return ColoredBox(
      color: palette.background,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 36),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: DailyDropColors.signalGreen
                      .withValues(alpha: palette.isLight ? 0.10 : 0.16),
                ),
                child: const Icon(
                  LucideIcons.checkCircle2,
                  size: 32,
                  color: DailyDropColors.signalGreen,
                ),
              ),
              const SizedBox(height: 20),
              Text(
                'No more stories for you today',
                textAlign: TextAlign.center,
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                  color: palette.textPrimary,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                "You've reached the end of today's drops. Jump back to the top anytime.",
                textAlign: TextAlign.center,
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 13.5,
                  height: 1.5,
                  color: palette.textMuted,
                ),
              ),
              const SizedBox(height: 28),
              SizedBox(
                width: double.infinity,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: DailyDropColors.brandGradient,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: ElevatedButton.icon(
                    onPressed: () {
                      MotionCurves.impactLight();
                      onGoToTop();
                    },
                    icon: const Icon(LucideIcons.arrowUp, size: 17),
                    label: Text(
                      'Go to Top',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.transparent,
                      shadowColor: Colors.transparent,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 15),
                      shape: const StadiumBorder(),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              TextButton.icon(
                onPressed: isRefreshing
                    ? null
                    : () {
                        MotionCurves.tapTick();
                        onCheckNewDrops();
                      },
                icon: Icon(
                  LucideIcons.refreshCw,
                  size: 14,
                  color: palette.textMuted,
                ),
                label: Text(
                  isRefreshing ? 'Checking...' : 'Check for new drops',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: palette.textMuted,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

