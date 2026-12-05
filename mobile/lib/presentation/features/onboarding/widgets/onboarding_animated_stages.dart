import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:siri_wave/siri_wave.dart';

import 'package:daily_drop/core/animations/drop_loader.dart';
import 'package:daily_drop/core/theme/app_theme.dart';
import 'package:daily_drop/core/utils/size_config.dart';

enum OnboardingVisualType { dropShorts, audioAnchor, contributeLink, squadChat }

class OnboardingAnimatedStage extends StatelessWidget {
  const OnboardingAnimatedStage({
    super.key,
    required this.visual,
    required this.palette,
  });

  final OnboardingVisualType visual;
  final AppPalette palette;

  @override
  Widget build(BuildContext context) {
    return switch (visual) {
      OnboardingVisualType.dropShorts => DropLoader(size: SizeConfig.r(118)),
      OnboardingVisualType.audioAnchor => const _AudioAnchorAnimatedVisual(),
      OnboardingVisualType.contributeLink =>
        _ContributeLinkAnimatedVisual(palette: palette),
      OnboardingVisualType.squadChat =>
        _SquadChatAnimatedVisual(palette: palette),
    };
  }
}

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
      padding: EdgeInsets.all(SizeConfig.r(20)),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: SizeConfig.r(68),
            height: SizeConfig.r(68),
            decoration: BoxDecoration(
              gradient: DailyDropColors.brandGradient,
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: DailyDropColors.neuralIndigo.withValues(alpha: 0.36),
                  blurRadius: SizeConfig.r(22),
                  offset: Offset(0, SizeConfig.h(8)),
                ),
              ],
            ),
            child: Icon(
              LucideIcons.headphones,
              size: SizeConfig.r(30),
              color: Colors.white,
            ),
          )
              .animate(onPlay: (c) => c.repeat(reverse: true))
              .scaleXY(
                begin: 0.96,
                end: 1.07,
                duration: 1100.ms,
                curve: Curves.easeInOut,
              ),
          SizeConfig.verticalSpacer(2.0),
          Container(
            height: SizeConfig.h(58),
            padding: EdgeInsets.symmetric(
              horizontal: SizeConfig.relativeWidth(2.6),
            ),
            decoration: BoxDecoration(
              color: const Color(0xFF0A1120),
              borderRadius: BorderRadius.circular(SizeConfig.r(18)),
              border: Border.all(
                color: DailyDropColors.electricSky.withValues(alpha: 0.3),
              ),
            ),
            child: SiriWaveform.ios9(
              controller: _waveController,
              options: IOS9SiriWaveformOptions(
                height: SizeConfig.h(54),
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

class _ContributeLinkAnimatedVisual extends StatelessWidget {
  const _ContributeLinkAnimatedVisual({required this.palette});

  final AppPalette palette;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: SizeConfig.r(170),
      height: SizeConfig.r(170),
      child: Stack(
        alignment: Alignment.center,
        children: [
          Container(
            width: SizeConfig.r(120),
            height: SizeConfig.r(120),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                color: DailyDropColors.signalGreen.withValues(alpha: 0.35),
                width: 2,
              ),
            ),
          )
              .animate(onPlay: (c) => c.repeat())
              .scaleXY(
                begin: 0.65,
                end: 1.32,
                duration: 1800.ms,
                curve: Curves.easeOut,
              )
              .fadeOut(duration: 1800.ms),
          Container(
            width: SizeConfig.r(120),
            height: SizeConfig.r(120),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                color: DailyDropColors.electricSky.withValues(alpha: 0.35),
                width: 2,
              ),
            ),
          )
              .animate(delay: 900.ms, onPlay: (c) => c.repeat())
              .scaleXY(
                begin: 0.65,
                end: 1.32,
                duration: 1800.ms,
                curve: Curves.easeOut,
              )
              .fadeOut(duration: 1800.ms),
          Container(
            width: SizeConfig.r(82),
            height: SizeConfig.r(82),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  DailyDropColors.signalGreen,
                  DailyDropColors.electricSky,
                ],
              ),
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: DailyDropColors.signalGreen.withValues(alpha: 0.32),
                  blurRadius: SizeConfig.r(22),
                  offset: Offset(0, SizeConfig.h(8)),
                ),
              ],
            ),
            child: Icon(
              LucideIcons.send,
              size: SizeConfig.r(32),
              color: Colors.white,
            ),
          )
              .animate(onPlay: (c) => c.repeat(reverse: true))
              .moveY(
                begin: 5,
                end: -7,
                duration: 1300.ms,
                curve: Curves.easeInOut,
              ),
          Positioned(
            right: SizeConfig.r(16),
            top: SizeConfig.r(26),
            child: Container(
              padding: EdgeInsets.symmetric(
                horizontal: SizeConfig.w(10),
                vertical: SizeConfig.h(5),
              ),
              decoration: BoxDecoration(
                color: palette.background,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: palette.border),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.08),
                    blurRadius: SizeConfig.r(10),
                  ),
                ],
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    LucideIcons.link2,
                    size: SizeConfig.r(12),
                    color: DailyDropColors.signalGreen,
                  ),
                  SizeConfig.horizontalSpacer(1.0),
                  Text(
                    '+Drop',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: SizeConfig.sp(10.5),
                      fontWeight: FontWeight.w700,
                      color: palette.textPrimary,
                    ),
                  ),
                ],
              ),
            )
                .animate(onPlay: (c) => c.repeat(reverse: true))
                .moveY(
                  begin: -3,
                  end: 5,
                  duration: 1500.ms,
                  curve: Curves.easeInOut,
                ),
          ),
        ],
      ),
    );
  }
}

class _SquadChatAnimatedVisual extends StatelessWidget {
  const _SquadChatAnimatedVisual({required this.palette});

  final AppPalette palette;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.all(SizeConfig.r(20)),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: Container(
              padding: EdgeInsets.symmetric(
                horizontal: SizeConfig.w(13),
                vertical: SizeConfig.h(9),
              ),
              decoration: BoxDecoration(
                color: palette.background,
                borderRadius: BorderRadius.circular(SizeConfig.r(16)),
                border: Border.all(color: palette.border),
              ),
              child: Text(
                '2x faster inference?!',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: SizeConfig.sp(11.5),
                  fontWeight: FontWeight.w700,
                  color: palette.textPrimary,
                ),
              ),
            )
                .animate(onPlay: (c) => c.repeat(reverse: true))
                .moveY(
                  begin: 3,
                  end: -4,
                  duration: 1300.ms,
                  curve: Curves.easeInOut,
                ),
          ),
          SizeConfig.verticalSpacer(1.2),
          Align(
            alignment: Alignment.centerRight,
            child: Container(
              padding: EdgeInsets.symmetric(
                horizontal: SizeConfig.w(13),
                vertical: SizeConfig.h(9),
              ),
              decoration: BoxDecoration(
                gradient: DailyDropColors.brandGradient,
                borderRadius: BorderRadius.circular(SizeConfig.r(16)),
              ),
              child: Text(
                'Shipping it today 🚀',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: SizeConfig.sp(11.5),
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                ),
              ),
            )
                .animate(delay: 300.ms, onPlay: (c) => c.repeat(reverse: true))
                .moveY(
                  begin: -3,
                  end: 4,
                  duration: 1300.ms,
                  curve: Curves.easeInOut,
                ),
          ),
          SizeConfig.verticalSpacer(2.0),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (final (idx, emoji) in ['🔥', '🚀', '🤯'].indexed)
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: SizeConfig.w(5)),
                  child: Container(
                    width: SizeConfig.r(40),
                    height: SizeConfig.r(40),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: palette.background,
                      shape: BoxShape.circle,
                      border: Border.all(color: palette.accentBorder),
                    ),
                    child: Text(
                      emoji,
                      style: TextStyle(fontSize: SizeConfig.sp(18)),
                    ),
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
