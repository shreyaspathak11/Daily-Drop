import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';

import 'package:daily_drop/core/animations/motion_curves.dart';
import 'package:daily_drop/core/theme/app_theme.dart';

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
          padding: const EdgeInsets.symmetric(horizontal: 32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Stack(
                clipBehavior: Clip.none,
                alignment: Alignment.center,
                children: [
                  Container(
                    width: 82,
                    height: 82,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: DailyDropColors.neuralIndigo
                              .withValues(alpha: 0.34),
                          blurRadius: 28,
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
                      width: 26,
                      height: 26,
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
                        size: 12,
                        color: palette.isLight
                            ? Colors.white
                            : const Color(0xFF0F172A),
                      ),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 24),

              Text(
                'Sign in for more drops',
                textAlign: TextAlign.center,
                style: AppFonts.display(
                  size: 22,
                  weight: FontWeight.w800,
                  letterSpacing: -0.4,
                  color: palette.textPrimary,
                ),
              ),

              const SizedBox(height: 8),

              Text(
                "You've read your 2 free stories. Sign in to unlock today's full feed.",
                textAlign: TextAlign.center,
                style: AppFonts.body(
                  size: 13.5,
                  height: 1.5,
                  color: palette.textMuted,
                ),
              ),

              const SizedBox(height: 28),

              SizedBox(
                width: double.infinity,
                height: 52,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: DailyDropColors.brandGradient,
                    borderRadius: BorderRadius.circular(999),
                    boxShadow: [
                      BoxShadow(
                        color: DailyDropColors.neuralIndigo
                            .withValues(alpha: 0.32),
                        blurRadius: 18,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  child: ElevatedButton(
                    onPressed: () {
                      MotionCurves.impactLight();
                      onSignIn();
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.transparent,
                      shadowColor: Colors.transparent,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          'Sign in to continue',
                          style: AppFonts.display(
                            size: 14.5,
                            weight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(width: 8),
                        const Icon(
                          LucideIcons.arrowRight,
                          size: 16,
                          color: Colors.white,
                        ),
                      ],
                    ),
                  ),
                ),
              ),

              const SizedBox(height: 12),

              TextButton.icon(
                onPressed: () {
                  MotionCurves.tapTick();
                  onGoToTop();
                },
                icon: Icon(
                  LucideIcons.arrowUp,
                  size: 15,
                  color: palette.textMuted,
                ),
                label: Text(
                  'Back to top',
                  style: AppFonts.body(
                    size: 13,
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
