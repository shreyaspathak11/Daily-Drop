import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:siri_wave/siri_wave.dart';

import 'package:daily_drop/core/animations/motion_curves.dart';
import 'package:daily_drop/core/theme/app_theme.dart';
import 'package:daily_drop/data/preferences_provider.dart';
import 'package:daily_drop/features/audio_briefing/audio_controller.dart';

class _LyricLine {
  const _LyricLine({
    required this.segmentIndex,
    required this.text,
    required this.charStart,
    required this.charEnd,
  });

  final int segmentIndex;
  final String text;
  final int charStart;
  final int charEnd;
}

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

  final Map<int, GlobalKey> _lineKeys = {};
  int _lastScrolledLine = -1;

  static final RegExp _sentenceSplitter = RegExp(r'[^.!?]+(?:[.!?]+|$)');

  String _formatSpeed(double speed) {
    if (speed == speed.roundToDouble()) return '${speed.toInt()}x';
    return '${speed}x';
  }

  /// Merges all story scripts into one continuous YouTube Music-style lyric stream.
  List<_LyricLine> _buildMergedLyrics(List<AudioSegment> segments) {
    final lines = <_LyricLine>[];
    for (var sIdx = 0; sIdx < segments.length; sIdx++) {
      final raw = segments[sIdx].scriptText;
      final matches = _sentenceSplitter.allMatches(raw);
      for (final m in matches) {
        final piece = m.group(0)?.trim() ?? '';
        if (piece.isEmpty) continue;
        final leadingSpaces = (m.group(0) ?? '').indexOf(piece);
        final start = m.start + (leadingSpaces > 0 ? leadingSpaces : 0);
        final end = start + piece.length;
        lines.add(
          _LyricLine(
            segmentIndex: sIdx,
            text: piece,
            charStart: start,
            charEnd: end,
          ),
        );
      }
    }
    return lines;
  }

  int _findActiveLineIndex(
    List<_LyricLine> lines,
    AudioBriefingState state,
  ) {
    if (lines.isEmpty) return -1;
    var firstInSegment = -1;
    for (var i = 0; i < lines.length; i++) {
      final line = lines[i];
      if (line.segmentIndex != state.activeIndex) continue;
      if (firstInSegment == -1) firstInSegment = i;
      if (state.wordStart >= line.charStart && state.wordStart < line.charEnd) {
        return i;
      }
    }
    if (firstInSegment != -1) {
      // If TTS progressed past the last sentence of this segment, hold on its last line
      if (state.wordStart > 0) {
        for (var i = lines.length - 1; i >= 0; i--) {
          if (lines[i].segmentIndex == state.activeIndex) return i;
        }
      }
      return firstInSegment;
    }
    return 0;
  }

  void _autoScrollToLine(int activeLineIndex) {
    if (activeLineIndex < 0 || activeLineIndex == _lastScrolledLine) return;
    _lastScrolledLine = activeLineIndex;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final ctx = _lineKeys[activeLineIndex]?.currentContext;
      if (ctx != null && mounted) {
        Scrollable.ensureVisible(
          ctx,
          duration: const Duration(milliseconds: 420),
          curve: Curves.easeOutCubic,
          alignment: 0.34,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final state = ref.watch(audioBriefingProvider);
    final controller = ref.read(audioBriefingProvider.notifier);
    final isSingle = state.mode == AudioBriefingMode.single;

    _siriController.amplitude = state.isPlaying ? 0.85 : 0.08;
    _siriController.speed = state.isPlaying ? 0.18 : 0.04;

    final lyricLines = _buildMergedLyrics(state.segments);
    final activeLineIdx = _findActiveLineIndex(lyricLines, state);
    _autoScrollToLine(activeLineIdx);

    return DraggableScrollableSheet(
      initialChildSize: isSingle ? 0.52 : 0.62,
      minChildSize: 0.38,
      maxChildSize: 0.78,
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

              // Minimal Header
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 0, 8, 6),
                child: Row(
                  children: [
                    Icon(
                      LucideIcons.headphones,
                      size: 17,
                      color: palette.textPrimary,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      isSingle ? 'Audio' : 'Top News',
                      style: AppFonts.display(
                        size: 16,
                        weight: FontWeight.w700,
                        color: palette.textPrimary,
                      ),
                    ),
                    const Spacer(),
                    IconButton(
                      onPressed: () => Navigator.of(context).pop(),
                      visualDensity: VisualDensity.compact,
                      icon: Icon(
                        LucideIcons.x,
                        size: 18,
                        color: palette.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),

              // Slim Waveform-Only Audio Strip (no headline clutter)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 18),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFF0A101F),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: palette.isLight
                          ? Colors.transparent
                          : palette.border,
                    ),
                  ),
                  child: SiriWaveform.ios9(
                    controller: _siriController,
                    options: const IOS9SiriWaveformOptions(
                      height: 40,
                      width: double.infinity,
                      showSupportBar: false,
                    ),
                  ),
                ),
              ),

              // ONE MERGED YOUTUBE MUSIC-STYLE LIVE LYRICS FLOW
              Expanded(
                child: lyricLines.isEmpty
                    ? Center(
                        child: Text(
                          state.isOptimizingScript
                              ? 'Preparing audio...'
                              : 'No audio queued.',
                          style: AppFonts.body(
                            size: 14,
                            color: palette.textMuted,
                          ),
                        ),
                      )
                    : ShaderMask(
                        shaderCallback: (bounds) => const LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          stops: [0.0, 0.12, 0.86, 1.0],
                          colors: [
                            Colors.transparent,
                            Colors.white,
                            Colors.white,
                            Colors.transparent,
                          ],
                        ).createShader(bounds),
                        blendMode: BlendMode.dstIn,
                        child: ListView.builder(
                          controller: scrollController,
                          physics: const BouncingScrollPhysics(),
                          padding: const EdgeInsets.fromLTRB(20, 22, 20, 64),
                          itemCount: lyricLines.length,
                          itemBuilder: (context, index) {
                            final line = lyricLines[index];
                            final isCurrentLine = index == activeLineIdx;
                            final isPast =
                                activeLineIdx >= 0 && index < activeLineIdx;
                            final lineKey = _lineKeys.putIfAbsent(
                              index,
                              () => GlobalKey(),
                            );

                            final localStart =
                                (state.wordStart - line.charStart)
                                    .clamp(0, line.text.length);
                            final localEnd =
                                (state.wordEnd - line.charStart)
                                    .clamp(0, line.text.length);

                            return GestureDetector(
                              key: lineKey,
                              onTap: () {
                                MotionCurves.tapTick();
                                controller.speakIndex(line.segmentIndex);
                              },
                              behavior: HitTestBehavior.opaque,
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 7,
                                ),
                                child: AnimatedDefaultTextStyle(
                                  duration: const Duration(milliseconds: 260),
                                  curve: Curves.easeOutCubic,
                                  style: AppFonts.display(
                                    size: isCurrentLine ? 16.5 : 14.5,
                                    weight: isCurrentLine
                                        ? FontWeight.w700
                                        : FontWeight.w500,
                                    height: 1.48,
                                    letterSpacing: -0.2,
                                    color: isCurrentLine
                                        ? palette.textPrimary
                                        : palette.textMuted.withValues(
                                            alpha: isPast ? 0.34 : 0.50,
                                          ),
                                  ),
                                  child: _LyricLineText(
                                    text: line.text,
                                    highlightWord:
                                        isCurrentLine && state.isPlaying,
                                    wordStart: localStart,
                                    wordEnd: localEnd,
                                    accentColor: palette.accent,
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                      ),
              ),

              // Minimal Clean Transport Bar
              Container(
                padding: EdgeInsets.fromLTRB(
                  20,
                  8,
                  20,
                  10 + MediaQuery.paddingOf(context).bottom,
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
                    GestureDetector(
                      onTap: () async {
                        MotionCurves.tapTick();
                        final speed = await controller.cycleSpeed();
                        await ref
                            .read(preferencesProvider.notifier)
                            .setAudioSpeed(speed);
                      },
                      child: SizedBox(
                        width: 44,
                        child: Text(
                          _formatSpeed(state.speed),
                          style: AppFonts.label(
                            size: 12.5,
                            weight: FontWeight.w700,
                            color: palette.textPrimary,
                            letterSpacing: 0,
                          ),
                        ),
                      ),
                    ),

                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (!isSingle) ...[
                          IconButton(
                            onPressed: () {
                              MotionCurves.tapTick();
                              controller.previous();
                            },
                            visualDensity: VisualDensity.compact,
                            icon: Icon(
                              LucideIcons.skipBack,
                              size: 18,
                              color: palette.textPrimary,
                            ),
                          ),
                          const SizedBox(width: 10),
                        ],
                        GestureDetector(
                          onTap: () {
                            MotionCurves.impactLight();
                            controller.togglePlayPause();
                          },
                          child: Container(
                            width: 44,
                            height: 44,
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
                              size: 19,
                              color: palette.isLight
                                  ? Colors.white
                                  : const Color(0xFF0F172A),
                            ),
                          ),
                        ),
                        if (!isSingle) ...[
                          const SizedBox(width: 10),
                          IconButton(
                            onPressed: () {
                              MotionCurves.tapTick();
                              controller.next();
                            },
                            visualDensity: VisualDensity.compact,
                            icon: Icon(
                              LucideIcons.skipForward,
                              size: 18,
                              color: palette.textPrimary,
                            ),
                          ),
                        ],
                      ],
                    ),

                    const SizedBox(width: 44),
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

class _LyricLineText extends StatelessWidget {
  const _LyricLineText({
    required this.text,
    required this.highlightWord,
    required this.wordStart,
    required this.wordEnd,
    required this.accentColor,
  });

  final String text;
  final bool highlightWord;
  final int wordStart;
  final int wordEnd;
  final Color accentColor;

  @override
  Widget build(BuildContext context) {
    final baseStyle = DefaultTextStyle.of(context).style;
    if (!highlightWord ||
        wordEnd <= wordStart ||
        wordStart < 0 ||
        wordEnd > text.length) {
      return Text(text, style: baseStyle);
    }

    return RichText(
      text: TextSpan(
        style: baseStyle,
        children: [
          TextSpan(text: text.substring(0, wordStart)),
          TextSpan(
            text: text.substring(wordStart, wordEnd),
            style: baseStyle.copyWith(color: accentColor),
          ),
          TextSpan(text: text.substring(wordEnd)),
        ],
      ),
    );
  }
}

/// Sleek, minimal mini-player bar shown when audio plays in background.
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
        padding: const EdgeInsets.fromLTRB(12, 4, 4, 4),
        decoration: BoxDecoration(
          color: palette.isLight ? Colors.white : palette.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: palette.border),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(
                alpha: palette.isLight ? 0.08 : 0.35,
              ),
              blurRadius: 14,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          children: [
            Icon(
              LucideIcons.headphones,
              size: 16,
              color: palette.accent,
            ),
            const SizedBox(width: 9),
            Expanded(
              child: Text(
                current.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppFonts.body(
                  size: 12.5,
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
                size: 16,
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
                size: 15,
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
