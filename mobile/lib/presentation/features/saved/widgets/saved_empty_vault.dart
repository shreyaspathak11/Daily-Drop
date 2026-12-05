import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:lucide_icons/lucide_icons.dart';

import 'package:daily_drop/core/theme/app_theme.dart';
import 'package:daily_drop/core/utils/size_config.dart';
import 'package:daily_drop/core/widgets/button/primary_button.dart';

class SavedEmptyVault extends StatelessWidget {
  const SavedEmptyVault({
    super.key,
    required this.onExplore,
  });

  final VoidCallback onExplore;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return Center(
      child: Padding(
        padding: EdgeInsets.all(SizeConfig.r(28)),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: SizeConfig.r(110),
              height: SizeConfig.r(92),
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Transform.rotate(
                    angle: -0.12,
                    child: Container(
                      width: SizeConfig.r(72),
                      height: SizeConfig.r(58),
                      decoration: BoxDecoration(
                        color: palette.surface,
                        borderRadius: BorderRadius.circular(SizeConfig.r(16)),
                        border: Border.all(color: palette.border),
                      ),
                    ),
                  ),
                  Transform.rotate(
                    angle: 0.12,
                    child: Container(
                      width: SizeConfig.r(72),
                      height: SizeConfig.r(58),
                      decoration: BoxDecoration(
                        color: palette.accentSoft,
                        borderRadius: BorderRadius.circular(SizeConfig.r(16)),
                        border: Border.all(color: palette.accentBorder),
                      ),
                    ),
                  ),
                  Container(
                    width: SizeConfig.r(54),
                    height: SizeConfig.r(54),
                    decoration: BoxDecoration(
                      gradient: DailyDropColors.brandGradient,
                      borderRadius: BorderRadius.circular(SizeConfig.r(16)),
                      boxShadow: [
                        BoxShadow(
                          color: DailyDropColors.neuralIndigo
                              .withValues(alpha: 0.3),
                          blurRadius: SizeConfig.r(18),
                          offset: Offset(0, SizeConfig.h(6)),
                        ),
                      ],
                    ),
                    child: Icon(
                      LucideIcons.bookmark,
                      size: SizeConfig.r(24),
                      color: Colors.white,
                    ),
                  )
                      .animate(onPlay: (c) => c.repeat(reverse: true))
                      .moveY(begin: 0, end: -6, duration: 1400.ms),
                ],
              ),
            ),
            SizeConfig.verticalSpacer(2.2),
            Text(
              'Your reading vault is empty',
              style: AppFonts.display(
                size: SizeConfig.sp(19),
                weight: FontWeight.w700,
                color: palette.textPrimary,
              ),
            ),
            SizeConfig.verticalSpacer(0.8),
            Text(
              'Tap the bookmark icon on any short to keep great stories and papers for later.',
              textAlign: TextAlign.center,
              style: AppFonts.body(
                size: SizeConfig.sp(13.5),
                height: 1.5,
                color: palette.textMuted,
              ),
            ),
            SizeConfig.verticalSpacer(2.7),
            PrimaryButton(
              buttonText: 'Explore Feed',
              trailingIcon: LucideIcons.arrowRight,
              buttonWidth: SizeConfig.w(180),
              backgroundColor: palette.accent,
              borderRadius: SizeConfig.r(999),
              onPressed: onExplore,
            ),
          ],
        ),
      ),
    );
  }
}
