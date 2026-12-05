import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:daily_drop/core/animations/motion_curves.dart';
import 'package:daily_drop/core/theme/app_theme.dart';
import 'package:daily_drop/core/utils/size_config.dart';
import 'package:daily_drop/presentation/features/onboarding/widgets/onboarding_animated_stages.dart';

class OnboardingSlideData {
  const OnboardingSlideData({
    required this.badge,
    required this.title,
    required this.subtitle,
    required this.visual,
    required this.accentColor,
  });

  final String badge;
  final String title;
  final String subtitle;
  final OnboardingVisualType visual;
  final Color accentColor;
}

const onboardingSlides = <OnboardingSlideData>[
  OnboardingSlideData(
    badge: 'SHORTS',
    title: 'Pure tech signal.\nZero noise.',
    subtitle: 'AI & engineering news in 60 seconds.',
    visual: OnboardingVisualType.dropShorts,
    accentColor: DailyDropColors.electricSky,
  ),
  OnboardingSlideData(
    badge: 'AUDIO',
    title: 'Listen to\nTop News.',
    subtitle: 'Hands-free audio news on the go.',
    visual: OnboardingVisualType.audioAnchor,
    accentColor: DailyDropColors.neuralIndigo,
  ),
  OnboardingSlideData(
    badge: 'CONTRIBUTE',
    title: 'Drop a link.\nShape the feed.',
    subtitle: 'Share repos, papers, and launches.',
    visual: OnboardingVisualType.contributeLink,
    accentColor: DailyDropColors.signalGreen,
  ),
  OnboardingSlideData(
    badge: 'COMMUNITY',
    title: 'React & discuss\nwith builders.',
    subtitle: 'Live threads on every story.',
    visual: OnboardingVisualType.squadChat,
    accentColor: DailyDropColors.electricSky,
  ),
];

class OnboardingSlideCard extends StatelessWidget {
  const OnboardingSlideCard({
    super.key,
    required this.index,
    required this.slide,
  });

  final int index;
  final OnboardingSlideData slide;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return Padding(
      padding: EdgeInsets.symmetric(horizontal: SizeConfig.relativeWidth(7.4)),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: SizeConfig.r(224),
            height: SizeConfig.r(224),
            decoration: BoxDecoration(
              color: palette.surface,
              borderRadius: BorderRadius.circular(SizeConfig.r(44)),
              border: Border.all(color: palette.border),
              boxShadow: [
                BoxShadow(
                  color: slide.accentColor.withValues(
                    alpha: palette.isLight ? 0.14 : 0.24,
                  ),
                  blurRadius: SizeConfig.r(42),
                  offset: Offset(0, SizeConfig.h(18)),
                ),
              ],
            ),
            child: Center(
              child: OnboardingAnimatedStage(
                visual: slide.visual,
                palette: palette,
              ),
            ),
          )
              .animate(key: ValueKey('stage-$index'))
              .fadeIn(duration: 300.ms)
              .scale(
                begin: const Offset(0.94, 0.94),
                end: const Offset(1, 1),
                curve: MotionCurves.smoothOut,
              ),
          SizeConfig.verticalSpacer(4.4),
          Container(
            padding: EdgeInsets.symmetric(
              horizontal: SizeConfig.w(13),
              vertical: SizeConfig.h(6),
            ),
            decoration: BoxDecoration(
              color: palette.accentSoft,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: palette.accentBorder),
            ),
            child: Text(
              slide.badge,
              style: GoogleFonts.plusJakartaSans(
                fontSize: SizeConfig.sp(10.5),
                fontWeight: FontWeight.w700,
                letterSpacing: 0.8,
                color: palette.accent,
              ),
            ),
          ),
          SizeConfig.verticalSpacer(2.0),
          Text(
            slide.title,
            textAlign: TextAlign.center,
            style: GoogleFonts.plusJakartaSans(
              fontSize: SizeConfig.sp(30),
              fontWeight: FontWeight.w800,
              height: 1.15,
              letterSpacing: -0.7,
              color: palette.textPrimary,
            ),
          ),
          SizeConfig.verticalSpacer(1.7),
          Text(
            slide.subtitle,
            textAlign: TextAlign.center,
            style: GoogleFonts.plusJakartaSans(
              fontSize: SizeConfig.sp(14.5),
              height: 1.55,
              color: palette.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}
