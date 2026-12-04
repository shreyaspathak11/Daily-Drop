import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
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
  bool _copied = false;

  String _formatSpeed(double speed) {
    if (speed == speed.roundToDouble()) return '${speed.toInt()}x';
    return '${speed}x';
  }

  Future<void> _copyTranscript(AudioBriefingState state) async {
    final transcript = state.segments
        .asMap()
        .entries
        .map((e) => '${e.key + 1}. ${e.value.scriptText}')
        .join('\n\n');
    await Clipboard.setData(ClipboardData(text: transcript));
    MotionCurves.tapTick();
    setState(() => _copied = true);
    await Future<void>.delayed(const Duration(seconds: 2));
    if (mounted) setState(() => _copied = false);
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final state = ref.watch(audioBriefingProvider);
    final controller = ref.read(audioBriefingProvider.notifier);
    final current = state.currentSegment;

    // Smoothly modulate liquid Siri waveform with live playback state
    _siriController.amplitude = state.isPlaying ? 0.85 : 0.08;
    _siriController.speed = state.isPlaying ? 0.18 : 0.04;

    return DraggableScrollableSheet(
      initialChildSize: 0.86,
      minChildSize: 0.52,
      maxChildSize: 0.94,
      expand: false,
      builder: (context, scrollController) {
        return Container(
          decoration: BoxDecoration(
            color: palette.background,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(30)),
            border: Border(top: BorderSide(color: palette.border)),
          ),
          child: Column(
            children: [
              // Drag handle
              Container(
                margin: const EdgeInsets.only(top: 10, bottom: 8),
                width: 42,
                height: 4,
                decoration: BoxDecoration(
                  color: palette.border,
                  borderRadius: BorderRadius.circular(999),
                ),
              ),

              // Header row
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 4, 16, 12),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 30,
                          height: 30,
                          decoration: BoxDecoration(
                            gradient: DailyDropColors.brandGradient,
                            borderRadius: BorderRadius.circular(9),
                          ),
                          child: const Icon(
                            LucideIcons.headphones,
                            size: 15,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Audio Briefing',
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                                color: palette.textPrimary,
                              ),
                            ),
                            Text(
                              'TV Anchor Story Mode · Live Transcript',
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 11,
                                color: palette.textMuted,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                    Row(
                      children: [
                        GestureDetector(
                          onTap: () => _copyTranscript(state),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: palette.surface,
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(color: palette.border),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  _copied ? LucideIcons.check : LucideIcons.copy,
                                  size: 12,
                                  color: _copied
                                      ? DailyDropColors.signalGreen
                                      : palette.textSecondary,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  _copied ? 'Copied' : 'Copy',
                                  style: GoogleFonts.plusJakartaSans(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                    color: palette.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        IconButton(
                          onPressed: () => Navigator.of(context).pop(),
                          icon: Icon(
                            LucideIcons.x,
                            size: 18,
                            color: palette.textSecondary,
                          ),
                          visualDensity: VisualDensity.compact,
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              // Mode Selector Pills
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Row(
                  children: [
                    _ModeTab(
                      label: 'Top 5 Audio',
                      selected: state.mode == AudioBriefingMode.top5,
                      onTap: () {
                        MotionCurves.tapTick();
                        controller.switchMode(AudioBriefingMode.top5);
                      },
                    ),
                    const SizedBox(width: 8),
                    _ModeTab(
                      label: 'Full Feed',
                      selected: state.mode == AudioBriefingMode.full,
                      onTap: () {
                        MotionCurves.tapTick();
                        controller.switchMode(AudioBriefingMode.full);
                      },
                    ),
                    const SizedBox(width: 8),
                    _ModeTab(
                      label: 'This Story',
                      selected: state.mode == AudioBriefingMode.single,
                      onTap: () {
                        MotionCurves.tapTick();
                        controller.switchMode(AudioBriefingMode.single);
                      },
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 16),

              // Hardware-inspired Obsidian Card with Silky SiriWaveform.ios9
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Container(
                  padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [Color(0xFF0A1120), Color(0xFF111B33)],
                    ),
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(
                      color: DailyDropColors.electricSky.withValues(alpha: 0.28),
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: DailyDropColors.electricSky
                            .withValues(alpha: state.isPlaying ? 0.22 : 0.08),
                        blurRadius: 28,
                        offset: const Offset(0, 12),
                      ),
                    ],
                  ),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 8,
                            height: 8,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: state.isPlaying
                                  ? DailyDropColors.signalGreen
                                  : DailyDropColors.electricSkyLight,
                            ),
                          ),
                          const SizedBox(width: 7),
                          Text(
                            state.isOptimizingScript
                                ? 'CRAFTING TV ANCHOR SCRIPT...'
                                : (state.isPlaying
                                    ? (state.isAiAnchorScript
                                        ? 'AI ANCHOR · ON AIR'
                                        : 'ON AIR')
                                    : (state.isAiAnchorScript
                                        ? 'AI ANCHOR · READY'
                                        : 'PAUSED')),
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 1.0,
                              color: DailyDropColors.electricSkyLight,
                            ),
                          ),
                          const Spacer(),
                          if (current != null)
                            Text(
                              current.sourceLabel,
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 10,
                                fontWeight: FontWeight.w600,
                                color: Colors.white60,
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      SiriWaveform.ios9(
                        controller: _siriController,
                        options: const IOS9SiriWaveformOptions(
                          height: 68,
                          width: double.infinity,
                          showSupportBar: true,
                        ),
                      ),
                      const SizedBox(height: 8),
                      if (current != null)
                        Text(
                          current.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            height: 1.25,
                            color: Colors.white,
                          ),
                        ),
                    ],
                  ),
                ).animate().fadeIn(duration: 240.ms).slideY(begin: 0.04, end: 0),
              ),

              const SizedBox(height: 14),

              // Live Word-Highlighted Transcript List
              Expanded(
                child: state.segments.isEmpty
                    ? Center(
                        child: Text(
                          'No stories queued for audio briefing.',
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 13.5,
                            color: palette.textMuted,
                          ),
                        ),
                      )
                    : ListView.separated(
                        controller: scrollController,
                        physics: const BouncingScrollPhysics(),
                        padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
                        itemCount: state.segments.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 10),
                        itemBuilder: (context, index) {
                          final seg = state.segments[index];
                          final isActive = index == state.activeIndex;
                          return GestureDetector(
                            onTap: () {
                              MotionCurves.tapTick();
                              controller.speakIndex(index);
                            },
                            child: AnimatedContainer(
                              duration: MotionCurves.fast,
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: isActive
                                    ? palette.accentSoft
                                    : palette.surface,
                                borderRadius: BorderRadius.circular(18),
                                border: Border.all(
                                  color: isActive
                                      ? palette.accentBorder
                                      : palette.border,
                                ),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Text(
                                        '0${index + 1}',
                                        style: GoogleFonts.plusJakartaSans(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w700,
                                          color: isActive
                                              ? palette.accent
                                              : palette.textMuted,
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Text(
                                          seg.sourceLabel,
                                          style: GoogleFonts.plusJakartaSans(
                                            fontSize: 10,
                                            fontWeight: FontWeight.w600,
                                            color: palette.textMuted,
                                          ),
                                        ),
                                      ),
                                      if (widget.onJumpToDrop != null)
                                        GestureDetector(
                                          onTap: () {
                                            Navigator.of(context).pop();
                                            widget.onJumpToDrop!(seg.dropId);
                                          },
                                          child: Text(
                                            'Open card ↗',
                                            style: GoogleFonts.plusJakartaSans(
                                              fontSize: 11,
                                              fontWeight: FontWeight.w600,
                                              color: palette.accent,
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),
                                  const SizedBox(height: 6),
                                  _HighlightedTranscriptText(
                                    text: seg.scriptText,
                                    isActive: isActive && state.isPlaying,
                                    wordStart: state.wordStart,
                                    wordEnd: state.wordEnd,
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
              ),

              // Bottom Capsule Transport Dock
              Container(
                padding: EdgeInsets.fromLTRB(
                  20,
                  12,
                  20,
                  14 + MediaQuery.paddingOf(context).bottom,
                ),
                decoration: BoxDecoration(
                  color: palette.surface,
                  border: Border(top: BorderSide(color: palette.border)),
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
                      child: Container(
                        width: 54,
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: palette.background,
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(color: palette.border),
                        ),
                        child: Text(
                          _formatSpeed(state.speed),
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: palette.textPrimary,
                          ),
                        ),
                      ),
                    ),
                    Row(
                      children: [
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
                        const SizedBox(width: 8),
                        GestureDetector(
                          onTap: () {
                            MotionCurves.impactLight();
                            controller.togglePlayPause();
                          },
                          child: Container(
                            width: 56,
                            height: 56,
                            decoration: BoxDecoration(
                              gradient: DailyDropColors.brandGradient,
                              shape: BoxShape.circle,
                              boxShadow: [
                                BoxShadow(
                                  color: DailyDropColors.electricSky
                                      .withValues(alpha: 0.36),
                                  blurRadius: 18,
                                  offset: const Offset(0, 6),
                                ),
                              ],
                            ),
                            child: Icon(
                              state.isPlaying
                                  ? LucideIcons.pause
                                  : LucideIcons.play,
                              size: 24,
                              color: Colors.white,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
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
                    ),
                    SizedBox(
                      width: 54,
                      child: Text(
                        state.segments.isEmpty
                            ? '0 / 0'
                            : '${state.activeIndex + 1} / ${state.segments.length}',
                        textAlign: TextAlign.right,
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: palette.textMuted,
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

class _ModeTab extends StatelessWidget {
  const _ModeTab({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: MotionCurves.fast,
          padding: const EdgeInsets.symmetric(vertical: 8),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected
                ? (palette.isLight
                    ? const Color(0xFF0F172A)
                    : DailyDropColors.electricSky)
                : palette.surface,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: selected ? Colors.transparent : palette.border,
            ),
          ),
          child: Text(
            label,
            style: GoogleFonts.plusJakartaSans(
              fontSize: 11.5,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              color: selected ? Colors.white : palette.textSecondary,
            ),
          ),
        ),
      ),
    );
  }
}

class _HighlightedTranscriptText extends StatelessWidget {
  const _HighlightedTranscriptText({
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
    final baseStyle = GoogleFonts.plusJakartaSans(
      fontSize: 13.5,
      height: 1.5,
      color: isActive ? palette.textPrimary : palette.textSecondary,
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
          TextSpan(text: text.substring(0, wordStart)),
          TextSpan(
            text: text.substring(wordStart, wordEnd),
            style: baseStyle.copyWith(
              fontWeight: FontWeight.w700,
              color: Colors.white,
              backgroundColor: DailyDropColors.electricSky,
            ),
          ),
          TextSpan(text: text.substring(wordEnd)),
        ],
      ),
    );
  }
}

/// Floating collapsible mini-player bar shown over Shorts while briefing plays.
class AudioMiniPlayerBar extends ConsumerWidget {
  const AudioMiniPlayerBar({
    super.key,
    required this.onExpand,
  });

  final VoidCallback onExpand;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(audioBriefingProvider);
    final controller = ref.read(audioBriefingProvider.notifier);
    final current = state.currentSegment;
    if (current == null) return const SizedBox.shrink();

    return GestureDetector(
      onTap: onExpand,
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 9, 10, 9),
        decoration: BoxDecoration(
          color: const Color(0xFF0A1120).withValues(alpha: 0.96),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: DailyDropColors.electricSky.withValues(alpha: 0.35),
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.25),
              blurRadius: 20,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                gradient: DailyDropColors.brandGradient,
                borderRadius: BorderRadius.circular(11),
              ),
              child: const Icon(
                LucideIcons.headphones,
                size: 16,
                color: Colors.white,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    state.isPlaying ? 'PLAYING BRIEFING' : 'PAUSED BRIEFING',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 9.5,
                      fontWeight: FontWeight.w700,
                      color: DailyDropColors.electricSkyLight,
                    ),
                  ),
                  Text(
                    current.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                ],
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
                color: Colors.white,
              ),
              visualDensity: VisualDensity.compact,
            ),
            IconButton(
              onPressed: () {
                MotionCurves.tapTick();
                controller.stopAndClear();
              },
              icon: const Icon(
                LucideIcons.x,
                size: 16,
                color: Colors.white70,
              ),
              visualDensity: VisualDensity.compact,
            ),
          ],
        ),
      ).animate().fadeIn(duration: 200.ms).slideY(begin: 0.2, end: 0),
    );
  }
}
