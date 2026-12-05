import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:smooth_page_indicator/smooth_page_indicator.dart';

import 'package:daily_drop/core/theme/app_theme.dart';
import 'package:daily_drop/core/utils/size_config.dart';
import 'package:daily_drop/core/widgets/button/primary_button.dart';

class OnboardingFooterControls extends StatelessWidget {
  const OnboardingFooterControls({
    super.key,
    required this.controller,
    required this.slideCount,
    required this.isLastSlide,
    required this.onNext,
  });

  final PageController controller;
  final int slideCount;
  final bool isLastSlide;
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return Padding(
      padding: EdgeInsets.fromLTRB(
        SizeConfig.relativeWidth(6.4),
        SizeConfig.relativeHeight(1.2),
        SizeConfig.relativeWidth(6.4),
        SizeConfig.relativeHeight(3.0),
      ),
      child: Column(
        children: [
          SmoothPageIndicator(
            controller: controller,
            count: slideCount,
            effect: ExpandingDotsEffect(
              dotHeight: SizeConfig.r(8),
              dotWidth: SizeConfig.r(8),
              expansionFactor: 3.4,
              spacing: SizeConfig.w(8),
              activeDotColor: palette.accent,
              dotColor: palette.border,
            ),
          ),
          SizeConfig.verticalSpacer(2.7),
          PrimaryButton(
            buttonText: isLastSlide ? 'Continue to Sign In' : 'Next',
            useGradient: true,
            trailingIcon: LucideIcons.arrowRight,
            onPressed: onNext,
          ),
        ],
      ),
    );
  }
}
