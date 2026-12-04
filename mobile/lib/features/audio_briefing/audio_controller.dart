import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_tts/flutter_tts.dart';

import 'package:daily_drop/core/models/drop_model.dart';

enum AudioBriefingMode { top5, full, single }

class AudioSegment {
  const AudioSegment({
    required this.dropId,
    required this.title,
    required this.sourceLabel,
    required this.scriptText,
  });

  final String dropId;
  final String title;
  final String sourceLabel;
  final String scriptText;
}

class AudioBriefingState {
  const AudioBriefingState({
    this.isPlaying = false,
    this.hasActiveSession = false,
    this.segments = const [],
    this.activeIndex = 0,
    this.wordStart = 0,
    this.wordEnd = 0,
    this.mode = AudioBriefingMode.top5,
    this.speed = 1.0,
    this.sourceDrops = const [],
    this.singleDropId,
  });

  final bool isPlaying;
  final bool hasActiveSession;
  final List<AudioSegment> segments;
  final int activeIndex;
  final int wordStart;
  final int wordEnd;
  final AudioBriefingMode mode;
  final double speed;
  final List<DropItem> sourceDrops;
  final String? singleDropId;

  AudioSegment? get currentSegment =>
      activeIndex >= 0 && activeIndex < segments.length
          ? segments[activeIndex]
          : null;

  AudioBriefingState copyWith({
    bool? isPlaying,
    bool? hasActiveSession,
    List<AudioSegment>? segments,
    int? activeIndex,
    int? wordStart,
    int? wordEnd,
    AudioBriefingMode? mode,
    double? speed,
    List<DropItem>? sourceDrops,
    String? singleDropId,
  }) {
    return AudioBriefingState(
      isPlaying: isPlaying ?? this.isPlaying,
      hasActiveSession: hasActiveSession ?? this.hasActiveSession,
      segments: segments ?? this.segments,
      activeIndex: activeIndex ?? this.activeIndex,
      wordStart: wordStart ?? this.wordStart,
      wordEnd: wordEnd ?? this.wordEnd,
      mode: mode ?? this.mode,
      speed: speed ?? this.speed,
      sourceDrops: sourceDrops ?? this.sourceDrops,
      singleDropId: singleDropId ?? this.singleDropId,
    );
  }
}

class AudioBriefingNotifier extends StateNotifier<AudioBriefingState> {
  AudioBriefingNotifier() : super(const AudioBriefingState()) {
    _initTts();
  }

  final FlutterTts _tts = FlutterTts();
  bool _isDisposed = false;
  bool _manualStop = false;

  static const List<double> supportedSpeeds = [1.0, 1.25, 1.5, 1.75];

  Future<void> _initTts() async {
    await _tts.setLanguage('en-US');
    await _tts.setPitch(1.0);
    await _tts.setVolume(1.0);
    await _tts.setSpeechRate(_toPlatformRate(state.speed));

    _tts.setProgressHandler((String text, int start, int end, String word) {
      if (_isDisposed) return;
      state = state.copyWith(wordStart: start, wordEnd: end);
    });

    _tts.setCompletionHandler(() {
      if (_isDisposed || _manualStop) return;
      final nextIndex = state.activeIndex + 1;
      if (nextIndex < state.segments.length) {
        speakIndex(nextIndex);
      } else {
        state = state.copyWith(
          isPlaying: false,
          wordStart: 0,
          wordEnd: 0,
        );
      }
    });

    _tts.setCancelHandler(() {
      if (_isDisposed) return;
      if (!_manualStop) {
        state = state.copyWith(isPlaying: false);
      }
    });

    _tts.setErrorHandler((_) {
      if (_isDisposed) return;
      state = state.copyWith(isPlaying: false);
    });
  }

  // FlutterTts on Android maps ~0.5 to normal conversational 1.0x speed.
  double _toPlatformRate(double speed) => (speed * 0.52).clamp(0.4, 0.95);

  List<AudioSegment> _buildSegments({
    required List<DropItem> drops,
    required AudioBriefingMode mode,
    String? singleDropId,
  }) {
    final selected = switch (mode) {
      AudioBriefingMode.top5 => drops.take(5).toList(),
      AudioBriefingMode.full => drops,
      AudioBriefingMode.single => () {
          if (singleDropId != null) {
            final match = drops.where((d) => d.id == singleDropId).toList();
            if (match.isNotEmpty) return match;
          }
          return drops.isNotEmpty ? [drops.first] : <DropItem>[];
        }(),
    };

    return [
      for (var i = 0; i < selected.length; i++)
        AudioSegment(
          dropId: selected[i].id,
          title: selected[i].title,
          sourceLabel: selected[i].sourceLabel,
          scriptText: _composeScript(selected[i], i, selected.length, mode),
        ),
    ];
  }

  String _composeScript(
    DropItem drop,
    int index,
    int total,
    AudioBriefingMode mode,
  ) {
    final bullets = drop.cleanBullets;
    final prefix = mode == AudioBriefingMode.single
        ? ''
        : 'Story ${index + 1} of $total. ';
    final body = bullets.isEmpty
        ? drop.title
        : '${drop.title}. ${bullets.join(' ')}';
    return '$prefix$body';
  }

  void preparePlaylist({
    required List<DropItem> drops,
    required AudioBriefingMode mode,
    String? singleDropId,
    double? speed,
  }) {
    final segments = _buildSegments(
      drops: drops,
      mode: mode,
      singleDropId: singleDropId,
    );
    state = state.copyWith(
      sourceDrops: drops,
      singleDropId: singleDropId ?? state.singleDropId,
      mode: mode,
      segments: segments,
      activeIndex: 0,
      wordStart: 0,
      wordEnd: 0,
      hasActiveSession: segments.isNotEmpty,
      speed: speed ?? state.speed,
    );
  }

  Future<void> switchMode(AudioBriefingMode mode) async {
    if (state.sourceDrops.isEmpty) return;
    final wasPlaying = state.isPlaying;
    await _stopEngine();
    final segments = _buildSegments(
      drops: state.sourceDrops,
      mode: mode,
      singleDropId: state.singleDropId ?? state.currentSegment?.dropId,
    );
    state = state.copyWith(
      mode: mode,
      segments: segments,
      activeIndex: 0,
      wordStart: 0,
      wordEnd: 0,
      hasActiveSession: segments.isNotEmpty,
      isPlaying: false,
    );
    if (wasPlaying && segments.isNotEmpty) {
      await speakIndex(0);
    }
  }

  Future<void> playCurrent() async {
    if (state.segments.isEmpty) return;
    await speakIndex(state.activeIndex);
  }

  Future<void> speakIndex(int index) async {
    if (index < 0 || index >= state.segments.length) return;
    await _stopEngine();
    await _tts.setSpeechRate(_toPlatformRate(state.speed));
    state = state.copyWith(
      activeIndex: index,
      isPlaying: true,
      hasActiveSession: true,
      wordStart: 0,
      wordEnd: 0,
    );
    _manualStop = false;
    await _tts.speak(state.segments[index].scriptText);
  }

  Future<void> togglePlayPause() async {
    if (state.segments.isEmpty) return;
    if (state.isPlaying) {
      await _stopEngine();
      state = state.copyWith(isPlaying: false);
    } else {
      await speakIndex(state.activeIndex);
    }
  }

  Future<void> next() async {
    if (state.activeIndex + 1 < state.segments.length) {
      await speakIndex(state.activeIndex + 1);
    }
  }

  Future<void> previous() async {
    if (state.activeIndex > 0) {
      await speakIndex(state.activeIndex - 1);
    } else if (state.segments.isNotEmpty) {
      await speakIndex(0);
    }
  }

  Future<double> cycleSpeed() async {
    final currentIdx = supportedSpeeds.indexWhere(
      (s) => (s - state.speed).abs() < 0.01,
    );
    final nextSpeed = supportedSpeeds[(currentIdx + 1) % supportedSpeeds.length];
    state = state.copyWith(speed: nextSpeed);
    await _tts.setSpeechRate(_toPlatformRate(nextSpeed));
    if (state.isPlaying) {
      await speakIndex(state.activeIndex);
    }
    return nextSpeed;
  }

  Future<void> setSpeed(double speed) async {
    state = state.copyWith(speed: speed);
    await _tts.setSpeechRate(_toPlatformRate(speed));
  }

  Future<void> stopAndClear() async {
    await _stopEngine();
    state = state.copyWith(
      isPlaying: false,
      hasActiveSession: false,
      wordStart: 0,
      wordEnd: 0,
    );
  }

  Future<void> _stopEngine() async {
    _manualStop = true;
    try {
      await _tts.stop();
    } catch (_) {}
  }

  @override
  void dispose() {
    _isDisposed = true;
    _tts.stop();
    super.dispose();
  }
}

final audioBriefingProvider =
    StateNotifierProvider<AudioBriefingNotifier, AudioBriefingState>((ref) {
  return AudioBriefingNotifier();
});

