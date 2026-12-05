import 'package:flutter/foundation.dart';
import 'package:speech_to_text/speech_recognition_error.dart';
import 'package:speech_to_text/speech_to_text.dart';

/// On-device speech-to-text service backed by Android's local neural speech
/// recognition (`onDevice: true`) with automatic fallback if a device has not
/// downloaded an offline language pack yet.
class LocalTranscriptionService {
  final SpeechToText _speech = SpeechToText();

  bool _initialized = false;
  bool _onDeviceSupported = true;
  bool _isListening = false;
  bool _receivedWordsInSession = false;
  String? _localeId;

  VoidCallback? _retryWithoutOnDevice;
  ValueChanged<bool>? _onListeningChanged;
  ValueChanged<String>? _onError;

  bool get isListening => _isListening;
  bool get isUsingOnDevice => _onDeviceSupported;

  Future<bool> initialize({
    required ValueChanged<bool> onListeningChanged,
    ValueChanged<String>? onError,
  }) async {
    _onListeningChanged = onListeningChanged;
    _onError = onError;

    if (_initialized) return true;

    _initialized = await _speech.initialize(
      onStatus: _handleStatus,
      onError: _handleError,
    );

    if (_initialized) {
      _localeId = await _resolveEnglishLocale();
    }

    return _initialized;
  }

  Future<String?> _resolveEnglishLocale() async {
    try {
      final system = await _speech.systemLocale();
      if (system != null && system.localeId.toLowerCase().startsWith('en')) {
        return system.localeId;
      }
      final locales = await _speech.locales();
      for (final preferred in const ['en_US', 'en_IN', 'en_GB']) {
        final match = locales.where(
          (l) => l.localeId.toLowerCase() == preferred.toLowerCase(),
        );
        if (match.isNotEmpty) return match.first.localeId;
      }
      final anyEnglish = locales.where(
        (l) => l.localeId.toLowerCase().startsWith('en'),
      );
      if (anyEnglish.isNotEmpty) return anyEnglish.first.localeId;
    } catch (_) {}
    return 'en_US';
  }

  Future<void> startListening({
    required void Function(String words, bool isFinal) onTranscript,
    ValueChanged<double>? onSoundLevel,
  }) async {
    if (!_initialized) return;

    _receivedWordsInSession = false;

    Future<void> begin({required bool onDevice}) async {
      _setListening(true);
      try {
        await _speech.listen(
          onSoundLevelChange: onSoundLevel,
          listenOptions: SpeechListenOptions(
            localeId: _localeId,
            listenFor: const Duration(seconds: 45),
            pauseFor: const Duration(seconds: 4),
            onDevice: onDevice,
            partialResults: true,
            autoPunctuation: true,
            enableHapticFeedback: true,
            cancelOnError: false,
            listenMode: ListenMode.dictation,
          ),
          onResult: (result) {
            final words = result.recognizedWords.trim();
            if (words.isNotEmpty) {
              _receivedWordsInSession = true;
              onTranscript(words, result.finalResult);
            }
            if (result.finalResult) {
              _setListening(false);
            }
          },
        );
      } catch (_) {
        if (onDevice) {
          _onDeviceSupported = false;
          await begin(onDevice: false);
        } else {
          _setListening(false);
          _onError?.call('Voice transcription could not start.');
        }
      }
    }

    _retryWithoutOnDevice = () {
      _retryWithoutOnDevice = null;
      begin(onDevice: false);
    };

    await begin(onDevice: _onDeviceSupported);
  }

  Future<void> stop() async {
    _retryWithoutOnDevice = null;
    await _speech.stop();
    _setListening(false);
  }

  void dispose() {
    _retryWithoutOnDevice = null;
    _speech.stop();
  }

  void _handleStatus(String status) {
    if (status == 'done' || status == 'notListening') {
      _setListening(false);
    }
  }

  void _handleError(SpeechRecognitionError error) {
    final msg = error.errorMsg.toLowerCase();
    final isOnDeviceUnavailable = msg.contains('language') ||
        msg.contains('not_supported') ||
        msg.contains('client') ||
        msg.contains('recognizer_busy');

    if (_onDeviceSupported &&
        !_receivedWordsInSession &&
        isOnDeviceUnavailable &&
        _retryWithoutOnDevice != null) {
      _onDeviceSupported = false;
      final retry = _retryWithoutOnDevice;
      _retryWithoutOnDevice = null;
      retry?.call();
      return;
    }

    _setListening(false);
    if (!msg.contains('no_match') && !msg.contains('speech_timeout')) {
      _onError?.call('Could not transcribe audio. Please try again.');
    }
  }

  void _setListening(bool value) {
    if (_isListening == value) return;
    _isListening = value;
    _onListeningChanged?.call(value);
  }
}
