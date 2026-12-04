import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:speech_to_text/speech_to_text.dart';

import 'package:daily_drop/core/animations/motion_curves.dart';
import 'package:daily_drop/core/theme/app_theme.dart';

/// Reusable native voice transcription button powered by `speech_to_text`.
/// Streams live partial words straight into [controller] with a pulsing mic UI.
class VoiceDictateButton extends StatefulWidget {
  const VoiceDictateButton({
    super.key,
    required this.controller,
    this.compact = false,
    this.onListeningChanged,
  });

  final TextEditingController controller;
  final bool compact;
  final ValueChanged<bool>? onListeningChanged;

  @override
  State<VoiceDictateButton> createState() => _VoiceDictateButtonState();
}

class _VoiceDictateButtonState extends State<VoiceDictateButton> {
  final SpeechToText _speech = SpeechToText();
  bool _isListening = false;
  bool _initialized = false;

  @override
  void dispose() {
    _speech.stop();
    super.dispose();
  }

  void _setListening(bool value) {
    if (!mounted || _isListening == value) return;
    setState(() => _isListening = value);
    widget.onListeningChanged?.call(value);
  }

  Future<void> _toggle() async {
    MotionCurves.tapTick();

    if (_isListening) {
      await _speech.stop();
      _setListening(false);
      return;
    }

    if (!_initialized) {
      _initialized = await _speech.initialize(
        onStatus: (status) {
          if (status == 'done' || status == 'notListening') {
            _setListening(false);
          }
        },
        onError: (_) => _setListening(false),
      );
    }

    if (!_initialized) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Microphone permission is required for voice dictation.'),
          ),
        );
      }
      return;
    }

    final baseText = widget.controller.text.trim();
    _setListening(true);

    await _speech.listen(
      listenOptions: SpeechListenOptions(
        listenMode: ListenMode.dictation,
        partialResults: true,
        cancelOnError: true,
      ),
      onResult: (result) {
        final spoken = result.recognizedWords.trim();
        if (spoken.isEmpty) return;
        final combined = baseText.isEmpty ? spoken : '$baseText $spoken';
        widget.controller.text = combined;
        widget.controller.selection = TextSelection.fromPosition(
          TextPosition(offset: combined.length),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    if (widget.compact) {
      final micCircle = AnimatedContainer(
        duration: MotionCurves.fast,
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: _isListening ? DailyDropColors.coralRose : palette.background,
          shape: BoxShape.circle,
          border: Border.all(
            color: _isListening ? Colors.transparent : palette.border,
          ),
        ),
        child: Icon(
          _isListening ? LucideIcons.micOff : LucideIcons.mic,
          size: 17,
          color: _isListening ? Colors.white : palette.textSecondary,
        ),
      );

      return GestureDetector(
        onTap: _toggle,
        child: _isListening
            ? micCircle
                .animate(onPlay: (c) => c.repeat(reverse: true))
                .scaleXY(begin: 1.0, end: 1.1, duration: 480.ms)
            : micCircle,
      );
    }

    final pill = AnimatedContainer(
      duration: MotionCurves.fast,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: _isListening
            ? DailyDropColors.coralRose.withValues(alpha: 0.14)
            : palette.accentSoft,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: _isListening
              ? DailyDropColors.coralRose.withValues(alpha: 0.4)
              : palette.accentBorder,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            _isListening ? LucideIcons.micOff : LucideIcons.mic,
            size: 13,
            color: _isListening ? DailyDropColors.coralRose : palette.accent,
          ),
          const SizedBox(width: 5),
          Text(
            _isListening ? 'Listening...' : 'Voice Dictate',
            style: GoogleFonts.plusJakartaSans(
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              color: _isListening ? DailyDropColors.coralRose : palette.accent,
            ),
          ),
        ],
      ),
    );

    return GestureDetector(
      onTap: _toggle,
      child: _isListening
          ? pill
              .animate(onPlay: (c) => c.repeat(reverse: true))
              .fade(begin: 0.78, end: 1.0, duration: 500.ms)
          : pill,
    );
  }
}

