import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons/lucide_icons.dart';

import 'package:daily_drop/core/animations/motion_curves.dart';
import 'package:daily_drop/core/services/local_transcription_service.dart';
import 'package:daily_drop/core/theme/app_theme.dart';

/// Reusable local on-device voice transcription button.
/// Streams live partial words straight into [controller] using Android's
/// on-device speech AI with automatic fallback when offline packs aren't installed.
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
  final LocalTranscriptionService _transcriber = LocalTranscriptionService();
  bool _isListening = false;
  double _voiceScale = 1.0;

  @override
  void dispose() {
    _transcriber.dispose();
    super.dispose();
  }

  void _setListening(bool value) {
    if (!mounted || _isListening == value) return;
    setState(() {
      _isListening = value;
      if (!value) _voiceScale = 1.0;
    });
    widget.onListeningChanged?.call(value);
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  Future<void> _toggle() async {
    MotionCurves.tapTick();

    if (_isListening) {
      await _transcriber.stop();
      _setListening(false);
      return;
    }

    final ready = await _transcriber.initialize(
      onListeningChanged: _setListening,
      onError: _showMessage,
    );

    if (!ready) {
      _showMessage('Microphone permission is required for voice transcription.');
      return;
    }

    final baseText = widget.controller.text.trim();
    await _transcriber.startListening(
      onSoundLevel: (level) {
        if (!mounted || !_isListening) return;
        // Map dB range roughly -2..10 into a subtle 1.0..1.14 scale response
        final normalized = ((level + 2) / 12).clamp(0.0, 1.0);
        setState(() => _voiceScale = 1.0 + normalized * 0.14);
      },
      onTranscript: (spoken, _) {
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
      return GestureDetector(
        onTap: _toggle,
        child: AnimatedScale(
          scale: _isListening ? _voiceScale : 1.0,
          duration: const Duration(milliseconds: 110),
          child: AnimatedContainer(
            duration: MotionCurves.fast,
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color:
                  _isListening ? DailyDropColors.coralRose : palette.background,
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
          ),
        ),
      );
    }

    return GestureDetector(
      onTap: _toggle,
      child: AnimatedContainer(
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
              _isListening ? 'Listening...' : 'Voice',
              style: GoogleFonts.plusJakartaSans(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color:
                    _isListening ? DailyDropColors.coralRose : palette.accent,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
