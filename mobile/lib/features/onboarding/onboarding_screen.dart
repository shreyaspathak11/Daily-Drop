import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:smooth_page_indicator/smooth_page_indicator.dart';

import 'package:daily_drop/core/animations/drop_loader.dart';
import 'package:daily_drop/core/animations/motion_curves.dart';
import 'package:daily_drop/core/theme/app_theme.dart';
import 'package:daily_drop/data/preferences_provider.dart';

class _OnboardingSlide {
  const _OnboardingSlide({
    required this.badge,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.useDropStage,
    required this.accentColor,
  });

  final String badge;
  final String title;
  final String subtitle;
  final IconData icon;
  final bool useDropStage;
  final Color accentColor;
}

const _slides = <_OnboardingSlide>[
  _OnboardingSlide(
    badge: '60-SECOND SHORTS',
    title: 'Pure tech signal.\nZero noise.',
    subtitle:
        'Swipe vertically through crisp 3-bullet breakdowns of the biggest AI, research, and engineering releases.',
    icon: LucideIcons.layers,
    useDropStage: true,
    accentColor: DailyDropColors.electricSky,
  ),
  _OnboardingSlide(
    badge: 'HANDS-FREE AUDIO',
    title: 'Listen to the\nTop 5 Briefing.',
    subtitle:
        'Tap once for an instant voice briefing with live word-highlighted transcripts while you commute or build.',
    icon: LucideIcons.headphones,
    useDropStage: false,
    accentColor: DailyDropColors.neuralIndigo,
  ),
  _OnboardingSlide(
    badge: 'CONTRIBUTE TO TODAY\'S NEWS',
    title: 'Drop a link.\nShape the feed.',
    subtitle:
        'Spotted a killer repo, paper, or launch? Paste the URL or dictate a quick note to contribute to today\'s briefing.',
    icon: LucideIcons.plusCircle,
    useDropStage: false,
    accentColor: DailyDropColors.signalGreen,
  ),
  _OnboardingSlide(
    badge: 'REAL-TIME SQUAD CHAT',
    title: 'React & discuss\nwith builders.',
    subtitle:
        'Drop instant reactions, jump into live story threads, and share takes with voice dictation.',
    icon: LucideIcons.messageSquare,
    useDropStage: false,
    accentColor: DailyDropColors.electricSky,
  ),
];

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
    context.go('/login');
  }

  void _nextSlide() {
    MotionCurves.tapTick();
    if (_index < _slides.length - 1) {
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
    final isLast = _index == _slides.length - 1;

    return Scaffold(
      backgroundColor: palette.background,
      body: SafeArea(
        child: Column(
          children: [
            // Top bar with brand & Skip
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 14, 18, 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: Image.asset(
                          'assets/images/logo.png',
                          width: 26,
                          height: 26,
                          fit: BoxFit.cover,
                        ),
                      ),
                      const SizedBox(width: 9),
                      Text(
                        'DAILY DROP',
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1.0,
                          color: palette.textPrimary,
                        ),
                      ),
                    ],
                  ),
                  TextButton(
                    onPressed: _finishToSignIn,
                    child: Text(
                      'Skip',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: palette.textMuted,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // Horizontal Swipeable Slides
            Expanded(
              child: PageView.builder(
                controller: _pageController,
                physics: const BouncingScrollPhysics(),
                itemCount: _slides.length,
                onPageChanged: (i) {
                  MotionCurves.tapTick();
                  setState(() => _index = i);
                },
                itemBuilder: (context, i) {
                  final slide = _slides[i];
                  return Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 28),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        // Visual Stage
                        Container(
                          width: 220,
                          height: 220,
                          decoration: BoxDecoration(
                            color: palette.surface,
                            borderRadius: BorderRadius.circular(42),
                            border: Border.all(color: palette.border),
                            boxShadow: [
                              BoxShadow(
                                color: slide.accentColor
                                    .withValues(alpha: palette.isLight ? 0.14 : 0.24),
                                blurRadius: 42,
                                offset: const Offset(0, 18),
                              ),
                            ],
                          ),
                          child: Center(
                            child: slide.useDropStage
                                ? const DropLoader(size: 112)
                                : Container(
                                    width: 92,
                                    height: 92,
                                    decoration: BoxDecoration(
                                      gradient: LinearGradient(
                                        begin: Alignment.topLeft,
                                        end: Alignment.bottomRight,
                                        colors: [
                                          slide.accentColor,
                                          DailyDropColors.neuralIndigo,
                                        ],
                                      ),
                                      borderRadius: BorderRadius.circular(28),
                                    ),
                                    child: Icon(
                                      slide.icon,
                                      size: 40,
                                      color: Colors.white,
                                    ),
                                  ),
                          ),
                        )
                            .animate(key: ValueKey('stage-$i'))
                            .fadeIn(duration: 320.ms)
                            .scale(
                              begin: const Offset(0.94, 0.94),
                              end: const Offset(1, 1),
                              curve: MotionCurves.smoothOut,
                            ),
                        const SizedBox(height: 36),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: palette.accentSoft,
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(color: palette.accentBorder),
                          ),
                          child: Text(
                            slide.badge,
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.8,
                              color: palette.accent,
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          slide.title,
                          textAlign: TextAlign.center,
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 30,
                            fontWeight: FontWeight.w700,
                            height: 1.15,
                            letterSpacing: -0.7,
                            color: palette.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 14),
                        Text(
                          slide.subtitle,
                          textAlign: TextAlign.center,
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 14.5,
                            height: 1.55,
                            color: palette.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),

            // Live 120fps Finger-Tracking Pill Indicator + CTA
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 10, 24, 24),
              child: Column(
                children: [
                  SmoothPageIndicator(
                    controller: _pageController,
                    count: _slides.length,
                    effect: ExpandingDotsEffect(
                      dotHeight: 8,
                      dotWidth: 8,
                      expansionFactor: 3.4,
                      spacing: 8,
                      activeDotColor: palette.accent,
                      dotColor: palette.border,
                    ),
                  ),
                  const SizedBox(height: 22),
                  SizedBox(
                    width: double.infinity,
                    height: 54,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: DailyDropColors.brandGradient,
                        borderRadius: BorderRadius.circular(18),
                        boxShadow: [
                          BoxShadow(
                            color: DailyDropColors.electricSky
                                .withValues(alpha: 0.30),
                            blurRadius: 20,
                            offset: const Offset(0, 8),
                          ),
                        ],
                      ),
                      child: ElevatedButton(
                        onPressed: _nextSlide,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.transparent,
                          shadowColor: Colors.transparent,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(18),
                          ),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              isLast ? 'Continue to Sign In' : 'Next',
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 15.5,
                                fontWeight: FontWeight.w700,
                                color: Colors.white,
                              ),
                            ),
                            const SizedBox(width: 8),
                            const Icon(
                              LucideIcons.arrowRight,
                              size: 18,
                              color: Colors.white,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Swipe left or right to explore',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 11.5,
                      color: palette.textMuted,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
