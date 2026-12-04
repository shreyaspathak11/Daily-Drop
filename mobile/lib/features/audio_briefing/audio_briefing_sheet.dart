import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:siri_wave/siri_wave.dart';

import 'package:daily_drop/core/animations/motion_curves.dart';
import 'package:daily_drop/core/theme/app_theme.dart';
import 'package:daily_drop/data/preferences_provider.dart';
import 'package:daily_drop/features/audio_briefing/audio_controller.dart';

class AudioBriefingSheet extends ConsumerStatefulWidget {
  const AudioBriefingSheet({
    super.key,
    this.onJumpToDrop,
  });

  final void Function(String dropId)? onJumpToDrop;

  @override
  ConsumerState<AudioBriefingSheet> createState() => _AudioBriefingSheetState();
}

class _AudioBriefingSheetState extends ConsumerState<AudioBriefingSheet> {
  final IOS9SiriWaveformController _siriController = IOS9SiriWaveformController(
    amplitude: 0.75,
    speed: 0.16,
    color1: DailyDropColors.electricSkyLight,
    color2: DailyDropColors.neuralIndigo,
    color3: DailyDropColors.signalGreen,
  );

  String _formatSpeed(double speed) {
    if (speed == speed.roundToDouble()) return '${speed.toInt()}x';
    return '${speed}x';
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final state = ref.watch(audioBriefingProvider);
    final controller = ref.read(audioBriefingProvider.notifier);
    final current = state.currentSegment;
    final isSingle = state.mode == AudioBriefingMode.single;

    _siriController.amplitude = state.isPlaying ? 0.85 : 0.08;
    _siriController.speed = state.isPlaying ? 0.18 : 0.04;

    return DraggableScrollableSheet(
      initialChildSize: isSingle ? 0.68 : 0.76,
      minChildSize: 0.48,
      maxChildSize: 0.90,
      expand: false,
      builder: (context, scrollController) {
        return Container(
          decoration: BoxDecoration(
            color: palette.background,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
            border: Border(top: BorderSide(color: palette.border)),
          ),
          child: Column(
            children: [
              // Subtle drag handle
              Container(
                margin: const EdgeInsets.only(top: 10, bottom: 6),
                width: 38,
                height: 4,
                decoration: BoxDecoration(
                  color: palette.border,
                  borderRadius: BorderRadius.circular(999),
                ),
              ),

              // Minimal Header: clean icon + Top News / Audio + close icon
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 4, 10, 12),
                child: Row(
                  children: [
                    Icon(
                      LucideIcons.headphones,
                      size: 19,
                      color: palette.textPrimary,
                    ),
                    const SizedBox(width: 10),
                    Text(
                      isSingle ? 'Audio' : 'Top News',
                      style: AppFonts.display(
                        size: 18,
                        weight: FontWeight.w700,
                        color: palette.textPrimary,
                      ),
                    ),
                    const Spacer(),
                    IconButton(
                      onPressed: () => Navigator.of(context).pop(),
                      icon: Icon(
                        LucideIcons.x,
                        size: 20,
                        color: palette.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),

              // Clean Audio Stage (Waveform + Title)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Container(
                  padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
                  decoration: BoxDecoration(
                    color: const Color(0xFF0A101F),
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(
                      color: palette.isLight
                          ? Colors.transparent
                          : palette.border,
                    ),
                  ),
                  child: Column(
                    children: [
                      SiriWaveform.ios9(
                        controller: _siriController,
                        options: const IOS9SiriWaveformOptions(
                          height: 62,
                          width: double.infinity,
                          showSupportBar: false,
                        ),
                      ),
                      const SizedBox(height: 10),
                      if (current != null)
                        Text(
                          current.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                          style: AppFonts.display(
                            size: 15.5,
                            weight: FontWeight.w700,
                            height: 1.28,
                            color: Colors.white,
                          ),
                        ),
                    ],
                  ),
                ),
              ),

              // Clean Live Subtitles Area (single focused story subtitle)
              Expanded(
                child: SingleChildScrollView(
                  controller: scrollController,
                  physics: const BouncingScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(24, 22, 24, 20),
                  child: current == null
                      ? Center(
                          child: Text(
                            'No audio queued.',
                            style: AppFonts.body(
                              size: 14,
                              color: palette.textMuted,
                            ),
                          ),
                        )
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (state.isOptimizingScript)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 10),
                                child: Text(
                                  'Preparing audio...',
                                  style: AppFonts.label(
                                    size: 11.5,
                                    color: palette.textMuted,
                                    letterSpacing: 0.2,
                                  ),
                                ),
                              ),
                            _HighlightedSubtitleText(
                              text: current.scriptText,
                              isActive: state.isPlaying,
                              wordStart: state.wordStart,
                              wordEnd: state.wordEnd,
                            ),
                          ],
                        ),
                ),
              ),

              // Minimal Clean Transport Bar
              Container(
                padding: EdgeInsets.fromLTRB(
                  24,
                  12,
                  24,
                  14 + MediaQuery.paddingOf(context).bottom,
                ),
                decoration: BoxDecoration(
                  color: palette.background,
                  border: Border(
                    top: BorderSide(
                      color: palette.border.withValues(alpha: 0.75),
                      width: 0.8,
                    ),
                  ),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    // Speed pill
                    GestureDetector(
                      onTap: () async {
                        MotionCurves.tapTick();
                        final speed = await controller.cycleSpeed();
                        await ref
                            .read(preferencesProvider.notifier)
                            .setAudioSpeed(speed);
                      },
                      child: SizedBox(
                        width: 48,
                        child: Text(
                          _formatSpeed(state.speed),
                          style: AppFonts.label(
                            size: 13,
                            weight: FontWeight.w700,
                            color: palette.textPrimary,
                            letterSpacing: 0,
                          ),
                        ),
                      ),
                    ),

                    // Center controls
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (!isSingle) ...[
                          IconButton(
                            onPressed: () {
                              MotionCurves.tapTick();
                              controller.previous();
                            },
                            icon: Icon(
                              LucideIcons.skipBack,
                              size: 20,
                              color: palette.textPrimary,
                            ),
                          ),
                          const SizedBox(width: 12),
                        ],
                        GestureDetector(
                          onTap: () {
                            MotionCurves.impactLight();
                            controller.togglePlayPause();
                          },
                          child: Container(
                            width: 54,
                            height: 54,
                            decoration: BoxDecoration(
                              color: palette.isLight
                                  ? const Color(0xFF0F172A)
                                  : Colors.white,
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              state.isPlaying
                                  ? LucideIcons.pause
                                  : LucideIcons.play,
                              size: 22,
                              color: palette.isLight
                                  ? Colors.white
                                  : const Color(0xFF0F172A),
                            ),
                          ),
                        ),
                        if (!isSingle) ...[
                          const SizedBox(width: 12),
                          IconButton(
                            onPressed: () {
                              MotionCurves.tapTick();
                              controller.next();
                            },
                            icon: Icon(
                              LucideIcons.skipForward,
                              size: 20,
                              color: palette.textPrimary,
                            ),
                          ),
                        ],
                      ],
                    ),

                    // Subtle spacer / quiet counter only for Top News
                    SizedBox(
                      width: 48,
                      child: isSingle
                          ? const SizedBox.shrink()
                          : Text(
                              '${state.activeIndex + 1}/${state.segments.length}',
                              textAlign: TextAlign.right,
                              style: AppFonts.label(
                                size: 12,
                                weight: FontWeight.w600,
                                color: palette.textMuted,
                                letterSpacing: 0,
                              ),
                            ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _HighlightedSubtitleText extends StatelessWidget {
  const _HighlightedSubtitleText({
    required this.text,
    required this.isActive,
    required this.wordStart,
    required this.wordEnd,
  });

  final String text;
  final bool isActive;
  final int wordStart;
  final int wordEnd;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final baseStyle = AppFonts.body(
      size: 16.5,
      height: 1.65,
      weight: FontWeight.w500,
      color: isActive ? palette.textSecondary : palette.textPrimary,
    );

    if (!isActive ||
        wordEnd <= wordStart ||
        wordStart < 0 ||
        wordEnd > text.length) {
      return Text(text, style: baseStyle);
    }

    return RichText(
      text: TextSpan(
        style: baseStyle,
        children: [
          TextSpan(
            text: text.substring(0, wordStart),
            style: baseStyle.copyWith(color: palette.textPrimary),
          ),
          TextSpan(
            text: text.substring(wordStart, wordEnd),
            style: baseStyle.copyWith(
              fontWeight: FontWeight.w700,
              color: palette.accent,
            ),
          ),
          TextSpan(text: text.substring(wordEnd)),
        ],
      ),
    );
  }
}

/// Sleek, minimal Spotify/Apple-style mini-player bar shown when audio plays in background.
class AudioMiniPlayerBar extends ConsumerWidget {
  const AudioMiniPlayerBar({
    super.key,
    required this.onExpand,
  });

  final VoidCallback onExpand;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = context.palette;
    final state = ref.watch(audioBriefingProvider);
    final controller = ref.read(audioBriefingProvider.notifier);
    final current = state.currentSegment;
    if (current == null) return const SizedBox.shrink();

    return GestureDetector(
      onTap: onExpand,
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 8, 6, 8),
        decoration: BoxDecoration(
          color: palette.isLight ? Colors.white : palette.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: palette.border),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(
                alpha: palette.isLight ? 0.08 : 0.35,
              ),
              blurRadius: 18,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Row(
          children: [
            Icon(
              LucideIcons.headphones,
              size: 18,
              color: palette.accent,
            ),
            const SizedBox(width: 11),
            Expanded(
              child: Text(
                current.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppFonts.body(
                  size: 13.5,
                  weight: FontWeight.w600,
                  color: palette.textPrimary,
                ),
              ),
            ),
            IconButton(
              onPressed: () {
                MotionCurves.tapTick();
                controller.togglePlayPause();
              },
              icon: Icon(
                state.isPlaying ? LucideIcons.pause : LucideIcons.play,
                size: 18,
                color: palette.textPrimary,
              ),
              visualDensity: VisualDensity.compact,
            ),
            IconButton(
              onPressed: () {
                MotionCurves.tapTick();
                controller.stopAndClear();
              },
              icon: Icon(
                LucideIcons.x,
                size: 17,
                color: palette.textMuted,
              ),
              visualDensity: VisualDensity.compact,
            ),
          ],
        ),
      ).animate().fadeIn(duration: 180.ms).slideY(begin: 0.16, end: 0),
    );
  }
}
