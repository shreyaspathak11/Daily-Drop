import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';

import 'package:daily_drop/core/theme/app_theme.dart';
import 'package:daily_drop/core/utils/size_config.dart';
import 'package:daily_drop/core/widgets/button/primary_button.dart';

class FeedbackSuccessView extends StatelessWidget {
  const FeedbackSuccessView({
    super.key,
    required this.onDone,
  });

  final VoidCallback onDone;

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
              width: SizeConfig.r(64),
              height: SizeConfig.r(64),
              decoration: BoxDecoration(
                color: DailyDropColors.signalGreen.withValues(alpha: 0.14),
                shape: BoxShape.circle,
              ),
              child: Icon(
                LucideIcons.check,
                size: SizeConfig.r(30),
                color: DailyDropColors.signalGreen,
              ),
            ),
            SizeConfig.verticalSpacer(2.2),
            Text(
              'Feedback Sent',
              style: AppFonts.display(
                size: SizeConfig.sp(22),
                weight: FontWeight.w700,
                color: palette.textPrimary,
              ),
            ),
            SizeConfig.verticalSpacer(1.0),
            Text(
              'Thanks for helping make Daily Drop better.',
              textAlign: TextAlign.center,
              style: AppFonts.body(
                size: SizeConfig.sp(14),
                color: palette.textSecondary,
              ),
            ),
            SizeConfig.verticalSpacer(3.0),
            PrimaryButton(
              buttonText: 'Done',
              buttonWidth: SizeConfig.w(140),
              borderRadius: SizeConfig.r(999),
              onPressed: onDone,
            ),
          ],
        ),
      ),
    );
  }
}
