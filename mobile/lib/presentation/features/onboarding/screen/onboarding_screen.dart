import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:daily_drop/core/animations/motion_curves.dart';
import 'package:daily_drop/core/constants/route_names.dart';
import 'package:daily_drop/core/theme/app_theme.dart';
import 'package:daily_drop/data/providers/app_providers.dart';
import 'package:daily_drop/presentation/features/onboarding/widgets/onboarding_footer_controls.dart';
import 'package:daily_drop/presentation/features/onboarding/widgets/onboarding_slide_card.dart';
import 'package:daily_drop/presentation/features/onboarding/widgets/onboarding_top_bar.dart';

class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  final PageController _pageController = PageController();
  int _index = 0;

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _finishToSignIn() async {
    MotionCurves.impactLight();
    await ref.read(preferencesProvider.notifier).markOnboarded();
    if (!mounted) return;
    context.go(RouteNames.login);
  }

  void _nextSlide() {
    MotionCurves.tapTick();
    if (_index < onboardingSlides.length - 1) {
      _pageController.nextPage(
        duration: MotionCurves.pageTransition,
        curve: MotionCurves.smoothOut,
      );
    } else {
      _finishToSignIn();
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return Scaffold(
      backgroundColor: palette.background,
      body: SafeArea(
        child: Column(
          children: [
            OnboardingTopBar(onSkip: _finishToSignIn),
            Expanded(
              child: PageView.builder(
                controller: _pageController,
                physics: const BouncingScrollPhysics(),
                itemCount: onboardingSlides.length,
                onPageChanged: (i) {
                  MotionCurves.tapTick();
                  setState(() => _index = i);
                },
                itemBuilder: (context, i) => OnboardingSlideCard(
                  index: i,
                  slide: onboardingSlides[i],
                ),
              ),
            ),
            OnboardingFooterControls(
              controller: _pageController,
              slideCount: onboardingSlides.length,
              isLastSlide: _index == onboardingSlides.length - 1,
              onNext: _nextSlide,
            ),
          ],
        ),
      ),
    );
  }
}
