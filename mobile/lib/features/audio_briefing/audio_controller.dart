import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';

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
  Future<void>? _pendingLoad;
  int _playlistGeneration = 0;
  int _speechSessionId = 0;
  int _activeCharOffset = 0;
  bool _isDisposed = false;
  bool _manualStop = false;

  static const List<double> supportedSpeeds = [1.0, 1.25, 1.5, 1.75];
  static final RegExp _sentenceBoundary = RegExp(r'[^.!?]+(?:[.!?]+|$)');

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

  String _buildSingleStoryScript(DropItem drop) {
    final headline = drop.title.trim().replaceAll(RegExp(r'\.$'), '');
    final body = drop.cleanBullets
        .map((b) => b.trim().replaceAll(RegExp(r'\.$'), ''))
        .where((b) => b.isNotEmpty)
        .join('. ');
    return body.isEmpty ? '$headline.' : '$headline. $body.';
  }

  String _buildFallbackMergedScript(List<DropItem> drops) {
    const transitions = [
      'Welcome to Daily Drop. Leading today\'s tech briefing, ',
      'Moving over to our next story, ',
      'Meanwhile, across the tech world, ',
      'Also catching attention today, ',
      'And wrapping up today\'s briefing, ',
    ];
    final selected = drops.take(5).toList();
    final parts = <String>[];
    for (var i = 0; i < selected.length; i++) {
      final lead = transitions[i < transitions.length ? i : transitions.length - 1];
      parts.add('$lead${_buildSingleStoryScript(selected[i])}');
    }
    if (parts.length > 1) {
      parts.add('That\'s your Daily Drop — stay sharp, and we\'ll see you next time.');
    }
    return parts.join(' ').trim();
  }

  void preparePlaylist({
    required List<DropItem> drops,
    required AudioBriefingMode mode,
    String? singleDropId,
    double? speed,
  }) {
    final gen = ++_playlistGeneration;

    // Single-story mode: speak & display that exact Short's text (100% aligned)
    if (mode == AudioBriefingMode.single) {
      _pendingLoad = null;
      final match = singleDropId != null
          ? drops.where((d) => d.id == singleDropId).toList()
          : <DropItem>[];
      final target = match.isNotEmpty
          ? match.first
          : (drops.isNotEmpty ? drops.first : null);

      final segments = target == null
          ? const <AudioSegment>[]
          : [
              AudioSegment(
                dropId: target.id,
                title: target.title,
                sourceLabel: target.sourceLabel,
                scriptText: _buildSingleStoryScript(target),
              ),
            ];

      state = state.copyWith(
        sourceDrops: drops,
        singleDropId: target?.id ?? singleDropId,
        mode: mode,
        segments: segments,
        activeIndex: 0,
        wordStart: 0,
        wordEnd: 0,
        hasActiveSession: segments.isNotEmpty,
        isOptimizingScript: false,
        isAiAnchorScript: false,
        speed: speed ?? state.speed,
      );
      return;
    }

    // Top News mode: fetch the pre-generated unified Top 5 AI briefing directly from backend
    state = state.copyWith(
      sourceDrops: drops,
      mode: AudioBriefingMode.top5,
      segments: const [],
      activeIndex: 0,
      wordStart: 0,
      wordEnd: 0,
      hasActiveSession: true,
      isOptimizingScript: true,
      isAiAnchorScript: false,
      speed: speed ?? state.speed,
    );

    _pendingLoad = _loadBackendTopBriefing(drops: drops, generation: gen);
  }

  Future<void> _loadBackendTopBriefing({
    required List<DropItem> drops,
    required int generation,
  }) async {
    String? scriptText;

    // 1. Primary fast path: read pre-generated merged Top 5 AI briefing from Supabase
    try {
      final row = await Supabase.instance.client
          .from('audio_briefings')
          .select('script_text')
          .eq('briefing_type', 'top_news')
          .order('created_at', ascending: false)
          .limit(1)
          .maybeSingle();

      final raw = row?['script_text']?.toString().trim();
      if (raw != null && raw.isNotEmpty) {
        scriptText = raw;
      }
    } catch (_) {}

    // 2. If table is empty, ask backend agent to merge Top 5 & persist it now
    if (scriptText == null || scriptText.isEmpty) {
      try {
        final res = await http
            .get(Uri.parse('${EnvConfig.agentServiceUrl}/audio/top-briefing'))
            .timeout(const Duration(seconds: 12));
        if (res.statusCode == 200) {
          final decoded = jsonDecode(res.body) as Map<String, dynamic>;
          final raw = decoded['script_text']?.toString().trim();
          if (raw != null && raw.isNotEmpty) {
            scriptText = raw;
          }
        }
      } catch (_) {}
    }

    if (_isDisposed || generation != _playlistGeneration) return;

    final finalScript = (scriptText != null && scriptText.isNotEmpty)
        ? scriptText
        : _buildFallbackMergedScript(drops);

    final segments = finalScript.isEmpty
        ? const <AudioSegment>[]
        : [
            AudioSegment(
              dropId: 'top-news',
              title: 'Top News',
              sourceLabel: 'TOP NEWS',
              scriptText: finalScript,
            ),
          ];

    state = state.copyWith(
      segments: segments,
      activeIndex: 0,
      wordStart: 0,
      wordEnd: 0,
      hasActiveSession: segments.isNotEmpty,
      isOptimizingScript: false,
      isAiAnchorScript: scriptText != null && scriptText.isNotEmpty,
    );
  }

  Future<void> playCurrent() async {
    final gen = _playlistGeneration;
    if (_pendingLoad != null) {
      await _pendingLoad;
      if (_isDisposed || gen != _playlistGeneration) return;
    }
    if (state.segments.isEmpty) return;
    await speakIndex(state.activeIndex, charOffset: _currentSentenceOffset());
  }

  Future<void> speakIndex(int index, {int charOffset = 0}) async {
    if (index < 0 || index >= state.segments.length) return;
    final session = ++_speechSessionId;
    await _stopEngine();
    await Future<void>.delayed(const Duration(milliseconds: 50));
    if (_isDisposed || session != _speechSessionId) return;

    final fullText = state.segments[index].scriptText;
    final safeOffset =
        charOffset.clamp(0, fullText.isEmpty ? 0 : fullText.length - 1);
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
    if (state.isOptimizingScript) return;
    if (state.segments.isEmpty) return;
    if (state.isPlaying) {
      await _stopEngine();
      state = state.copyWith(isPlaying: false);
    } else {
      await playCurrent();
    }
  }

  List<int> _sentenceOffsets() {
    final seg = state.currentSegment;
    if (seg == null) return const [];
    final offsets = <int>[];
    for (final m in _sentenceBoundary.allMatches(seg.scriptText)) {
      final piece = m.group(0)?.trim() ?? '';
      if (piece.isEmpty) continue;
      final leading = (m.group(0) ?? '').indexOf(piece);
      offsets.add(m.start + (leading > 0 ? leading : 0));
    }
    return offsets;
  }

  int _currentSentenceOffset() {
    final offsets = _sentenceOffsets();
    if (offsets.isEmpty || state.wordStart <= 0) return 0;
    var current = 0;
    for (final off in offsets) {
      if (off <= state.wordStart) {
        current = off;
      } else {
        break;
      }
    }
    return current;
  }

  Future<void> next() async {
    final offsets = _sentenceOffsets();
    if (offsets.isEmpty) return;
    final currentOff = _currentSentenceOffset();
    final idx = offsets.indexOf(currentOff);
    if (idx >= 0 && idx + 1 < offsets.length) {
      await speakIndex(state.activeIndex, charOffset: offsets[idx + 1]);
    } else {
      await _stopEngine();
      _activeCharOffset = 0;
      state = state.copyWith(isPlaying: false, wordStart: 0, wordEnd: 0);
    }
  }

  Future<void> previous() async {
    final offsets = _sentenceOffsets();
    if (offsets.isEmpty) return;
    final currentOff = _currentSentenceOffset();
    final idx = offsets.indexOf(currentOff);
    final prevIdx = idx > 0 ? idx - 1 : 0;
    await speakIndex(state.activeIndex, charOffset: offsets[prevIdx]);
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
    _activeCharOffset = 0;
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
