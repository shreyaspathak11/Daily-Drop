import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons/lucide_icons.dart';

import 'package:daily_drop/core/theme/app_theme.dart';
import 'package:daily_drop/core/utils/size_config.dart';
import 'package:daily_drop/core/widgets/button/primary_button.dart';

class SubmitSuccessView extends StatelessWidget {
  const SubmitSuccessView({
    super.key,
    required this.title,
    required this.onBackToFeed,
  });

  final String title;
  final VoidCallback onBackToFeed;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return Center(
      child: Padding(
        padding: EdgeInsets.all(SizeConfig.r(28)),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: SizeConfig.r(68),
              height: SizeConfig.r(68),
              decoration: BoxDecoration(
                color: DailyDropColors.signalGreen.withValues(alpha: 0.14),
                shape: BoxShape.circle,
              ),
              child: Icon(
                LucideIcons.checkCircle2,
                size: SizeConfig.r(34),
                color: DailyDropColors.signalGreen,
              ),
            ),
            SizeConfig.verticalSpacer(2.2),
            Text(
              'Story Dropped!',
              style: GoogleFonts.plusJakartaSans(
                fontSize: SizeConfig.sp(24),
                fontWeight: FontWeight.w700,
                color: palette.textPrimary,
              ),
            ),
            SizeConfig.verticalSpacer(1.0),
            Text(
              '"$title" is queued for AI summarization and review.',
              textAlign: TextAlign.center,
              style: GoogleFonts.plusJakartaSans(
                fontSize: SizeConfig.sp(14),
                height: 1.5,
                color: palette.textSecondary,
              ),
            ),
            SizeConfig.verticalSpacer(3.0),
            PrimaryButton(
              buttonText: 'Back to Shorts Feed',
              buttonWidth: SizeConfig.w(210),
              backgroundColor: palette.accent,
              borderRadius: SizeConfig.r(14),
              onPressed: onBackToFeed,
            ),
          ],
        ),
      ),
    );
  }
}
