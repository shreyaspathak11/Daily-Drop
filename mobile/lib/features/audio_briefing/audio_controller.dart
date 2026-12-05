import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:http/http.dart' as http;

import 'package:daily_drop/core/config/env_config.dart';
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

  AudioSegment copyWith({String? scriptText}) {
    return AudioSegment(
      dropId: dropId,
      title: title,
      sourceLabel: sourceLabel,
      scriptText: scriptText ?? this.scriptText,
    );
  }
}

class AudioBriefingState {
  const AudioBriefingState({
    this.isPlaying = false,
    this.hasActiveSession = false,
    this.isOptimizingScript = false,
    this.isAiAnchorScript = false,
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
  final bool isOptimizingScript;
  final bool isAiAnchorScript;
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
    bool? isOptimizingScript,
    bool? isAiAnchorScript,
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
      isOptimizingScript: isOptimizingScript ?? this.isOptimizingScript,
      isAiAnchorScript: isAiAnchorScript ?? this.isAiAnchorScript,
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
  final Map<String, List<AudioSegment>> _scriptCache = {};
  Future<void>? _pendingOptimization;
  int _playlistGeneration = 0;
  int _speechSessionId = 0;
  int _activeCharOffset = 0;
  bool _isDisposed = false;
  bool _manualStop = false;

  static const List<double> supportedSpeeds = [1.0, 1.25, 1.5, 1.75];

  Future<void> _initTts() async {
    await _tts.setLanguage('en-US');
    await _tts.setPitch(1.02);
    await _tts.setVolume(1.0);
    await _tts.setSpeechRate(_toPlatformRate(state.speed));

    _tts.setProgressHandler((String text, int start, int end, String word) {
      if (_isDisposed || _manualStop) return;
      state = state.copyWith(
        wordStart: _activeCharOffset + start,
        wordEnd: _activeCharOffset + end,
      );
    });

    _tts.setCompletionHandler(() {
      if (_isDisposed || _manualStop) return;
      final capturedSession = _speechSessionId;
      Future<void>.microtask(() {
        if (_isDisposed || _manualStop || capturedSession != _speechSessionId) {
          return;
        }
        final nextIndex = state.activeIndex + 1;
        if (nextIndex < state.segments.length) {
          speakIndex(nextIndex);
        } else {
          // Completed all stories: reset back to top and stop
          _activeCharOffset = 0;
          state = state.copyWith(
            isPlaying: false,
            activeIndex: 0,
            wordStart: 0,
            wordEnd: 0,
          );
        }
      });
    });

    _tts.setCancelHandler(() {
      if (_isDisposed || _manualStop) return;
      state = state.copyWith(isPlaying: false);
    });

    _tts.setErrorHandler((_) {
      if (_isDisposed || _manualStop) return;
      state = state.copyWith(isPlaying: false);
    });
  }

  // Calm conversational broadcast cadence on Android TTS.
  double _toPlatformRate(double speed) => (speed * 0.50).clamp(0.4, 0.92);

  List<DropItem> _selectDrops({
    required List<DropItem> drops,
    required AudioBriefingMode mode,
    String? singleDropId,
  }) {
    return switch (mode) {
      AudioBriefingMode.top5 => drops.take(5).toList(),
      AudioBriefingMode.full => drops.take(10).toList(),
      AudioBriefingMode.single => () {
          if (singleDropId != null) {
            final match = drops.where((d) => d.id == singleDropId).toList();
            if (match.isNotEmpty) return match;
          }
          return drops.isNotEmpty ? [drops.first] : <DropItem>[];
        }(),
    };
  }

  /// Conversational anchor-style fallback script (never point-wise).
  List<AudioSegment> _buildNarrativeFallback(
    List<DropItem> selected,
    AudioBriefingMode mode,
  ) {
    const transitions = [
      'Welcome to Daily Drop. Leading our tech briefing right now, ',
      'Shifting gears to our next story, ',
      'Meanwhile, across the tech world, ',
      'Also making waves today, ',
      'And rounding out today\'s briefing, ',
    ];

    return [
      for (var i = 0; i < selected.length; i++)
        AudioSegment(
          dropId: selected[i].id,
          title: selected[i].title,
          sourceLabel: selected[i].sourceLabel,
          scriptText: _composeAnchorFallback(
            selected[i],
            i,
            selected.length,
            mode,
            transitions,
          ),
        ),
    ];
  }

  String _composeAnchorFallback(
    DropItem drop,
    int index,
    int total,
    AudioBriefingMode mode,
    List<String> transitions,
  ) {
    final bullets = drop.cleanBullets
        .map((b) => b.trim().replaceAll(RegExp(r'\.$'), ''))
        .where((b) => b.isNotEmpty)
        .toList();
    final headline = drop.title.trim().replaceAll(RegExp(r'\.$'), '');

    final lead = mode == AudioBriefingMode.single
        ? 'Here is the latest on $headline. '
        : '${transitions[index < transitions.length ? index : transitions.length - 1]}$headline. ';

    final body = bullets.isEmpty ? '' : '${bullets.join('. ')}.';
    final outro = (mode != AudioBriefingMode.single &&
            total > 1 &&
            index == total - 1)
        ? ' That wraps up your Daily Drop briefing.'
        : '';
    return '$lead$body$outro'.trim();
  }

  String _buildCacheKey(List<DropItem> selected, AudioBriefingMode mode) {
    return '${mode.name}:${selected.map((d) => d.id).join(',')}';
  }

  void preparePlaylist({
    required List<DropItem> drops,
    required AudioBriefingMode mode,
    String? singleDropId,
    double? speed,
  }) {
    final selected = _selectDrops(
      drops: drops,
      mode: mode,
      singleDropId: singleDropId,
    );
    final cacheKey = _buildCacheKey(selected, mode);
    final cached = _scriptCache[cacheKey];
    final gen = ++_playlistGeneration;

    if (cached != null) {
      _pendingOptimization = null;
      state = state.copyWith(
        sourceDrops: drops,
        singleDropId: singleDropId ?? state.singleDropId,
        mode: mode,
        segments: cached,
        activeIndex: 0,
        wordStart: 0,
        wordEnd: 0,
        hasActiveSession: cached.isNotEmpty,
        isOptimizingScript: false,
        isAiAnchorScript: true,
        speed: speed ?? state.speed,
      );
      return;
    }

    final initialSegments = _buildNarrativeFallback(selected, mode);
    state = state.copyWith(
      sourceDrops: drops,
      singleDropId: singleDropId ?? state.singleDropId,
      mode: mode,
      segments: initialSegments,
      activeIndex: 0,
      wordStart: 0,
      wordEnd: 0,
      hasActiveSession: initialSegments.isNotEmpty,
      isOptimizingScript: selected.isNotEmpty,
      isAiAnchorScript: false,
      speed: speed ?? state.speed,
    );

    if (selected.isNotEmpty) {
      _pendingOptimization = _optimizeWithAiAnchor(
        selected: selected,
        mode: mode,
        cacheKey: cacheKey,
        generation: gen,
      );
    }
  }

  Future<void> _optimizeWithAiAnchor({
    required List<DropItem> selected,
    required AudioBriefingMode mode,
    required String cacheKey,
    required int generation,
  }) async {
    try {
      final res = await http
          .post(
            Uri.parse('${EnvConfig.agentServiceUrl}/audio/anchor-script'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'mode': mode.name,
              'stories': [
                for (final d in selected)
                  {
                    'drop_id': d.id,
                    'title': d.title,
                    'source_label': d.sourceLabel,
                    'bullets': d.cleanBullets,
                  },
              ],
            }),
          )
          .timeout(const Duration(seconds: 10));

      if (_isDisposed || generation != _playlistGeneration) return;

      if (res.statusCode == 200) {
        final decoded = jsonDecode(res.body) as Map<String, dynamic>;
        final rawSegments = decoded['segments'] as List? ?? [];
        final byId = <String, String>{};
        for (final item in rawSegments) {
          if (item is Map<String, dynamic>) {
            final id = item['drop_id']?.toString();
            final script = item['anchor_script']?.toString().trim();
            if (id != null && script != null && script.isNotEmpty) {
              byId[id] = script;
            }
          }
        }

        if (byId.isNotEmpty) {
          final upgraded = state.segments
              .map(
                (seg) => byId.containsKey(seg.dropId)
                    ? seg.copyWith(scriptText: byId[seg.dropId])
                    : seg,
              )
              .toList();
          _scriptCache[cacheKey] = upgraded;
          state = state.copyWith(
            segments: upgraded,
            isOptimizingScript: false,
            isAiAnchorScript: true,
          );
          return;
        }
      }
    } catch (_) {}

    if (!_isDisposed && generation == _playlistGeneration) {
      state = state.copyWith(isOptimizingScript: false);
    }
  }

  Future<void> switchMode(AudioBriefingMode mode) async {
    if (state.sourceDrops.isEmpty) return;
    final wasPlaying = state.isPlaying;
    await _stopEngine();
    preparePlaylist(
      drops: state.sourceDrops,
      mode: mode,
      singleDropId: state.singleDropId ?? state.currentSegment?.dropId,
      speed: state.speed,
    );
    state = state.copyWith(isPlaying: false);
    if (wasPlaying && state.segments.isNotEmpty) {
      await playCurrent();
    }
  }

  Future<void> playCurrent() async {
    if (state.segments.isEmpty) return;
    final gen = _playlistGeneration;
    if (_pendingOptimization != null) {
      await _pendingOptimization;
      if (_isDisposed || gen != _playlistGeneration) return;
    }
    await speakIndex(state.activeIndex);
  }

  Future<void> speakIndex(int index, {int charOffset = 0}) async {
    if (index < 0 || index >= state.segments.length) return;
    final session = ++_speechSessionId;
    await _stopEngine();
    // Brief settle window so Android TTS never drops the next speak() call on rapid speed taps
    await Future<void>.delayed(const Duration(milliseconds: 50));
    if (_isDisposed || session != _speechSessionId) return;

    final fullText = state.segments[index].scriptText;
    final safeOffset = charOffset.clamp(0, fullText.isEmpty ? 0 : fullText.length - 1);
    final slice = fullText.substring(safeOffset).trimLeft();
    _activeCharOffset = fullText.length - slice.length;

    await _tts.setSpeechRate(_toPlatformRate(state.speed));
    if (_isDisposed || session != _speechSessionId) return;

    state = state.copyWith(
      activeIndex: index,
      isPlaying: true,
      hasActiveSession: true,
      wordStart: _activeCharOffset,
      wordEnd: _activeCharOffset,
    );
    _manualStop = false;
    await _tts.speak(slice);
  }

  Future<void> togglePlayPause() async {
    if (state.segments.isEmpty) return;
    if (state.isPlaying) {
      await _stopEngine();
      state = state.copyWith(isPlaying: false);
    } else {
      await playCurrent();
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

  int _currentSentenceOffset() {
    final seg = state.currentSegment;
    if (seg == null || state.wordStart <= 0) return 0;
    final text = seg.scriptText;
    final before = text.substring(0, state.wordStart.clamp(0, text.length));
    final lastBoundary = before.lastIndexOf(RegExp(r'[.!?]\s+'));
    return lastBoundary == -1 ? 0 : lastBoundary + 2;
  }

  Future<double> cycleSpeed() async {
    final currentIdx = supportedSpeeds.indexWhere(
      (s) => (s - state.speed).abs() < 0.01,
    );
    final nextSpeed = supportedSpeeds[(currentIdx + 1) % supportedSpeeds.length];
    final resumeOffset = _currentSentenceOffset();
    state = state.copyWith(speed: nextSpeed);
    await _tts.setSpeechRate(_toPlatformRate(nextSpeed));
    if (state.isPlaying) {
      await speakIndex(state.activeIndex, charOffset: resumeOffset);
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
