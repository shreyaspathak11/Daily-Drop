import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons/lucide_icons.dart';

import 'package:daily_drop/core/animations/motion_curves.dart';
import 'package:daily_drop/core/theme/app_theme.dart';
import 'package:daily_drop/core/utils/size_config.dart';
import 'package:daily_drop/core/widgets/button/primary_button.dart';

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
          padding: EdgeInsets.symmetric(
            horizontal: SizeConfig.relativeWidth(9.5),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: SizeConfig.r(64),
                height: SizeConfig.r(64),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: DailyDropColors.signalGreen
                      .withValues(alpha: palette.isLight ? 0.10 : 0.16),
                ),
                child: Icon(
                  LucideIcons.checkCircle2,
                  size: SizeConfig.r(32),
                  color: DailyDropColors.signalGreen,
                ),
              ),
              SizeConfig.verticalSpacer(2.5),
              Text(
                'No more stories for you today',
                textAlign: TextAlign.center,
                style: GoogleFonts.plusJakartaSans(
                  fontSize: SizeConfig.sp(22),
                  fontWeight: FontWeight.w700,
                  color: palette.textPrimary,
                ),
              ),
              SizeConfig.verticalSpacer(1.0),
              Text(
                "You've reached the end of today's drops. Jump back to the top anytime.",
                textAlign: TextAlign.center,
                style: GoogleFonts.plusJakartaSans(
                  fontSize: SizeConfig.sp(13.5),
                  height: 1.5,
                  color: palette.textMuted,
                ),
              ),
              SizeConfig.verticalSpacer(3.4),
              PrimaryButton(
                buttonText: 'Go to Top',
                icon: LucideIcons.arrowUp,
                useGradient: true,
                onPressed: () {
                  MotionCurves.impactLight();
                  onGoToTop();
                },
              ),
              SizeConfig.verticalSpacer(1.5),
              TextButton.icon(
                onPressed: isRefreshing
                    ? null
                    : () {
                        MotionCurves.tapTick();
                        onCheckNewDrops();
                      },
                icon: Icon(
                  LucideIcons.refreshCw,
                  size: SizeConfig.r(14),
                  color: palette.textMuted,
                ),
                label: Text(
                  isRefreshing ? 'Checking...' : 'Check for new drops',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: SizeConfig.sp(12.5),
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
