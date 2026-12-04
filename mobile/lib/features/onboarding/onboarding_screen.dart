import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:siri_wave/siri_wave.dart';
import 'package:smooth_page_indicator/smooth_page_indicator.dart';

import 'package:daily_drop/core/animations/drop_loader.dart';
import 'package:daily_drop/core/animations/motion_curves.dart';
import 'package:daily_drop/core/theme/app_theme.dart';
import 'package:daily_drop/data/preferences_provider.dart';

enum _SlideVisualType { dropShorts, audioAnchor, contributeLink, squadChat }

class _OnboardingSlide {
  const _OnboardingSlide({
    required this.badge,
    required this.title,
    required this.subtitle,
    required this.visual,
    required this.accentColor,
  });

  final String badge;
  final String title;
  final String subtitle;
  final _SlideVisualType visual;
  final Color accentColor;
}

const _slides = <_OnboardingSlide>[
  _OnboardingSlide(
    badge: '60-SECOND SHORTS',
    title: 'Pure tech signal.\nZero noise.',
    subtitle:
        'Swipe vertically through crisp 3-bullet breakdowns of the biggest AI, research, and engineering releases.',
    visual: _SlideVisualType.dropShorts,
    accentColor: DailyDropColors.electricSky,
  ),
  _OnboardingSlide(
    badge: 'TV ANCHOR AUDIO',
    title: 'Listen to the\nTop 5 Briefing.',
    subtitle:
        'Tap once for an AI-crafted TV news anchor briefing with live word-highlighted transcripts while you commute.',
    visual: _SlideVisualType.audioAnchor,
    accentColor: DailyDropColors.neuralIndigo,
  ),
  _OnboardingSlide(
    badge: 'CONTRIBUTE TO TODAY\'S NEWS',
    title: 'Drop a link.\nShape the feed.',
    subtitle:
        'Spotted a killer repo, paper, or launch? Paste the URL or dictate a quick note to contribute to today\'s briefing.',
    visual: _SlideVisualType.contributeLink,
    accentColor: DailyDropColors.signalGreen,
  ),
  _OnboardingSlide(
    badge: 'REAL-TIME SQUAD CHAT',
    title: 'React & discuss\nwith builders.',
    subtitle:
        'Drop instant reactions, jump into live story threads, and share takes with voice dictation.',
    visual: _SlideVisualType.squadChat,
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
            // Top bar with rounded brand icon & Skip
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 14, 18, 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      ClipOval(
                        child: Image.asset(
                          'assets/images/logo.png',
                          width: 28,
                          height: 28,
                          fit: BoxFit.cover,
                        ),
                      ),
                      const SizedBox(width: 9),
                      Text(
                        'Daily Drop',
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.4,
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

            // Horizontal Swipeable Slides — ALL 4 continuously animated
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
                        Container(
                          width: 224,
                          height: 224,
                          decoration: BoxDecoration(
                            color: palette.surface,
                            borderRadius: BorderRadius.circular(44),
                            border: Border.all(color: palette.border),
                            boxShadow: [
                              BoxShadow(
                                color: slide.accentColor.withValues(
                                  alpha: palette.isLight ? 0.14 : 0.24,
                                ),
                                blurRadius: 42,
                                offset: const Offset(0, 18),
                              ),
                            ],
                          ),
                          child: Center(
                            child: _OnboardingAnimatedStage(
                              visual: slide.visual,
                              palette: palette,
                            ),
                          ),
                        )
                            .animate(key: ValueKey('stage-$i'))
                            .fadeIn(duration: 300.ms)
                            .scale(
                              begin: const Offset(0.94, 0.94),
                              end: const Offset(1, 1),
                              curve: MotionCurves.smoothOut,
                            ),
                        const SizedBox(height: 36),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 13,
                            vertical: 6,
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
                            fontWeight: FontWeight.w800,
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
                    height: 56,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: DailyDropColors.brandGradient,
                        borderRadius: BorderRadius.circular(999),
                        boxShadow: [
                          BoxShadow(
                            color: DailyDropColors.neuralIndigo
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
                            borderRadius: BorderRadius.circular(999),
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
                  const SizedBox(height: 10),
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

class _OnboardingAnimatedStage extends StatelessWidget {
  const _OnboardingAnimatedStage({
    required this.visual,
    required this.palette,
  });

  final _SlideVisualType visual;
  final AppPalette palette;

  @override
  Widget build(BuildContext context) {
    return switch (visual) {
      _SlideVisualType.dropShorts => const DropLoader(size: 118),
      _SlideVisualType.audioAnchor => const _AudioAnchorAnimatedVisual(),
      _SlideVisualType.contributeLink =>
        _ContributeLinkAnimatedVisual(palette: palette),
      _SlideVisualType.squadChat =>
        _SquadChatAnimatedVisual(palette: palette),
    };
  }
}

/// Slide 2: Live SiriWaveform + breathing glowing headphone orb
class _AudioAnchorAnimatedVisual extends StatefulWidget {
  const _AudioAnchorAnimatedVisual();

  @override
  State<_AudioAnchorAnimatedVisual> createState() =>
      _AudioAnchorAnimatedVisualState();
}

class _AudioAnchorAnimatedVisualState
    extends State<_AudioAnchorAnimatedVisual> {
  final IOS9SiriWaveformController _waveController = IOS9SiriWaveformController(
    amplitude: 0.78,
    speed: 0.16,
    color1: DailyDropColors.electricSkyLight,
    color2: DailyDropColors.neuralIndigo,
    color3: DailyDropColors.signalGreen,
  );

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 68,
            height: 68,
            decoration: BoxDecoration(
              gradient: DailyDropColors.brandGradient,
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: DailyDropColors.neuralIndigo.withValues(alpha: 0.36),
                  blurRadius: 22,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: const Icon(
              LucideIcons.headphones,
              size: 30,
              color: Colors.white,
            ),
          )
              .animate(onPlay: (c) => c.repeat(reverse: true))
              .scaleXY(begin: 0.96, end: 1.07, duration: 1100.ms, curve: Curves.easeInOut),
          const SizedBox(height: 16),
          Container(
            height: 58,
            padding: const EdgeInsets.symmetric(horizontal: 10),
            decoration: BoxDecoration(
              color: const Color(0xFF0A1120),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: DailyDropColors.electricSky.withValues(alpha: 0.3),
              ),
            ),
            child: SiriWaveform.ios9(
              controller: _waveController,
              options: const IOS9SiriWaveformOptions(
                height: 54,
                width: double.infinity,
                showSupportBar: false,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Slide 3: Levitating circular link orb with expanding radar pulse rings
class _ContributeLinkAnimatedVisual extends StatelessWidget {
  const _ContributeLinkAnimatedVisual({required this.palette});

  final AppPalette palette;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 170,
      height: 170,
      child: Stack(
        alignment: Alignment.center,
        children: [
          // Expanding radar ring 1
          Container(
            width: 120,
            height: 120,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                color: DailyDropColors.signalGreen.withValues(alpha: 0.35),
                width: 2,
              ),
            ),
          )
              .animate(onPlay: (c) => c.repeat())
              .scaleXY(begin: 0.65, end: 1.32, duration: 1800.ms, curve: Curves.easeOut)
              .fadeOut(duration: 1800.ms),

          // Expanding radar ring 2 (staggered)
          Container(
            width: 120,
            height: 120,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                color: DailyDropColors.electricSky.withValues(alpha: 0.35),
                width: 2,
              ),
            ),
          )
              .animate(delay: 900.ms, onPlay: (c) => c.repeat())
              .scaleXY(begin: 0.65, end: 1.32, duration: 1800.ms, curve: Curves.easeOut)
              .fadeOut(duration: 1800.ms),

          // Floating circular Drop orb
          Container(
            width: 82,
            height: 82,
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [DailyDropColors.signalGreen, DailyDropColors.electricSky],
              ),
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: DailyDropColors.signalGreen.withValues(alpha: 0.32),
                  blurRadius: 22,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: const Icon(
              LucideIcons.send,
              size: 32,
              color: Colors.white,
            ),
          )
              .animate(onPlay: (c) => c.repeat(reverse: true))
              .moveY(begin: 5, end: -7, duration: 1300.ms, curve: Curves.easeInOut),

          // Floating mini link badge
          Positioned(
            right: 16,
            top: 26,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: palette.background,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: palette.border),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.08),
                    blurRadius: 10,
                  ),
                ],
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    LucideIcons.link2,
                    size: 12,
                    color: DailyDropColors.signalGreen,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    '+Drop',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      color: palette.textPrimary,
                    ),
                  ),
                ],
              ),
            )
                .animate(onPlay: (c) => c.repeat(reverse: true))
                .moveY(begin: -3, end: 5, duration: 1500.ms, curve: Curves.easeInOut),
          ),
        ],
      ),
    );
  }
}

/// Slide 4: Live floating Squad Chat bubbles + popping emoji reaction pills
class _SquadChatAnimatedVisual extends StatelessWidget {
  const _SquadChatAnimatedVisual({required this.palette});

  final AppPalette palette;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          // Chat bubble 1
          Align(
            alignment: Alignment.centerLeft,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 9),
              decoration: BoxDecoration(
                color: palette.background,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: palette.border),
              ),
              child: Text(
                '2x faster inference?!',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: palette.textPrimary,
                ),
              ),
            )
                .animate(onPlay: (c) => c.repeat(reverse: true))
                .moveY(begin: 3, end: -4, duration: 1300.ms, curve: Curves.easeInOut),
          ),
          const SizedBox(height: 10),
          // Chat bubble 2 (gradient reply)
          Align(
            alignment: Alignment.centerRight,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 9),
              decoration: BoxDecoration(
                gradient: DailyDropColors.brandGradient,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Text(
                'Shipping it today 🚀',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                ),
              ),
            )
                .animate(delay: 300.ms, onPlay: (c) => c.repeat(reverse: true))
                .moveY(begin: -3, end: 4, duration: 1300.ms, curve: Curves.easeInOut),
          ),
          const SizedBox(height: 16),
          // Popping reaction pills row
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (final (idx, emoji) in ['🔥', '🚀', '🤯'].indexed)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 5),
                  child: Container(
                    width: 40,
                    height: 40,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: palette.background,
                      shape: BoxShape.circle,
                      border: Border.all(color: palette.accentBorder),
                    ),
                    child: Text(emoji, style: const TextStyle(fontSize: 18)),
                  )
                      .animate(
                        delay: (idx * 260).ms,
                        onPlay: (c) => c.repeat(reverse: true),
                      )
                      .scaleXY(
                        begin: 0.92,
                        end: 1.14,
                        duration: 900.ms,
                        curve: Curves.easeInOut,
                      ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
