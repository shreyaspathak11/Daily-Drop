import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';

import 'package:daily_drop/core/animations/motion_curves.dart';
import 'package:daily_drop/core/theme/app_theme.dart';
import 'package:daily_drop/core/utils/size_config.dart';
import 'package:daily_drop/core/widgets/button/primary_button.dart';

/// Full-screen gate shown after the 2 free preview stories for guest users.
class SignInGatePage extends StatelessWidget {
  const SignInGatePage({
    super.key,
    required this.onSignIn,
    required this.onGoToTop,
  });

  final VoidCallback onSignIn;
  final VoidCallback onGoToTop;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return ColoredBox(
      color: palette.background,
      child: Center(
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: SizeConfig.relativeWidth(8.5),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Stack(
                clipBehavior: Clip.none,
                alignment: Alignment.center,
                children: [
                  Container(
                    width: SizeConfig.r(82),
                    height: SizeConfig.r(82),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: DailyDropColors.neuralIndigo
                              .withValues(alpha: 0.34),
                          blurRadius: SizeConfig.r(28),
                        ),
                      ],
                    ),
                    child: ClipOval(
                      child: Image.asset(
                        'assets/images/logo.png',
                        fit: BoxFit.cover,
                      ),
                    ),
                  ),
                  Positioned(
                    right: -2,
                    bottom: -2,
                    child: Container(
                      width: SizeConfig.r(26),
                      height: SizeConfig.r(26),
                      decoration: BoxDecoration(
                        color: palette.isLight
                            ? const Color(0xFF0F172A)
                            : DailyDropColors.electricSky,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: palette.background,
                          width: 2.5,
                        ),
                      ),
                      child: Icon(
                        LucideIcons.lock,
                        size: SizeConfig.r(12),
                        color: palette.isLight
                            ? Colors.white
                            : const Color(0xFF0F172A),
                      ),
                    ),
                  ),
                ],
              ),
              SizeConfig.verticalSpacer(3.0),
              Text(
                'Sign in for more drops',
                textAlign: TextAlign.center,
                style: AppFonts.display(
                  size: SizeConfig.sp(22),
                  weight: FontWeight.w800,
                  letterSpacing: -0.4,
                  color: palette.textPrimary,
                ),
              ),
              SizeConfig.verticalSpacer(1.0),
              Text(
                "You've read your 2 free stories. Sign in to unlock today's full feed.",
                textAlign: TextAlign.center,
                style: AppFonts.body(
                  size: SizeConfig.sp(13.5),
                  height: 1.5,
                  color: palette.textMuted,
                ),
              ),
              SizeConfig.verticalSpacer(3.4),
              PrimaryButton(
                buttonText: 'Sign in to continue',
                useGradient: true,
                trailingIcon: LucideIcons.arrowRight,
                onPressed: () {
                  MotionCurves.impactLight();
                  onSignIn();
                },
              ),
              SizeConfig.verticalSpacer(1.5),
              TextButton.icon(
                onPressed: () {
                  MotionCurves.tapTick();
                  onGoToTop();
                },
                icon: Icon(
                  LucideIcons.arrowUp,
                  size: SizeConfig.r(15),
                  color: palette.textMuted,
                ),
                label: Text(
                  'Back to top',
                  style: AppFonts.body(
                    size: SizeConfig.sp(13),
                    weight: FontWeight.w600,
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
