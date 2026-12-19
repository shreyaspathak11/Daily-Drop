import 'dart:math' as math;
import 'dart:typed_data';

import 'package:audioplayers/audioplayers.dart';

/// Pure-Dart procedural hydro-arcade sound & looping soundtrack engine for Catch the Drop.
/// Synthesizes crisp in-memory 16-bit PCM WAV buffers (zero bundled MP3 bloat) played via
/// `audioplayers` with dedicated BGM loop and low-latency SFX players.
class CatchTheDropAudioEngine {
  CatchTheDropAudioEngine({bool initialMuted = false})
      : _muted = initialMuted,
        _bgmPlayer = AudioPlayer(),
        _sfxPlayer = AudioPlayer() {
    _configurePlayers();
  }

  static const int _sampleRate = 22050;

  final AudioPlayer _bgmPlayer;
  final AudioPlayer _sfxPlayer;
  bool _muted;
  bool _musicActive = false;

  late final Uint8List _ambientLoopWav = _buildAmbientLoopWav();
  late final Uint8List _spawnWav = _buildSpawnWav();
  late final Uint8List _catchCorrectWav = _buildCatchWav(correct: true);
  late final Uint8List _catchWrongWav = _buildCatchWav(correct: false);
  late final Uint8List _burstCorrectWav = _buildBurstWav(correct: true);
  late final Uint8List _burstWrongWav = _buildBurstWav(correct: false);
  late final Uint8List _missWav = _buildMissWav();
  late final Uint8List _victoryWav = _buildVictoryWav(isPerfect: false);
  late final Uint8List _perfectVictoryWav = _buildVictoryWav(isPerfect: true);
  late final Uint8List _wheelTickWav = _buildWheelTickWav();
  late final Uint8List _evolutionWav = _buildEvolutionWav();
  late final Uint8List _xpCompleteWav = _buildXpCompleteWav();
  late final Uint8List _avatarPreviewWav = _buildAvatarPreviewWav();
  late final List<Uint8List> _xpTickWavs = List<Uint8List>.generate(
    8,
    (idx) => _buildXpTickWav(idx / 7.0),
  );

  bool get isMuted => _muted;

  Future<void> _configurePlayers() async {
    try {
      await _bgmPlayer.setReleaseMode(ReleaseMode.loop);
      await _bgmPlayer.setVolume(_muted ? 0.0 : 0.34);
      await _sfxPlayer.setReleaseMode(ReleaseMode.stop);
      await _sfxPlayer.setVolume(_muted ? 0.0 : 0.85);
    } catch (_) {
      // Safe no-op in headless/test environments
    }
  }

  Future<void> setMuted(bool muted) async {
    _muted = muted;
    try {
      await _bgmPlayer.setVolume(muted ? 0.0 : 0.34);
      await _sfxPlayer.setVolume(muted ? 0.0 : 0.85);
      if (muted) {
        await _bgmPlayer.pause();
      } else if (_musicActive) {
        await startMusic();
      }
    } catch (_) {}
  }

  Future<void> startMusic() async {
    _musicActive = true;
    if (_muted) return;
    try {
      await _bgmPlayer.setReleaseMode(ReleaseMode.loop);
      await _bgmPlayer.setVolume(0.34);
      await _bgmPlayer.play(BytesSource(_ambientLoopWav));
    } catch (_) {}
  }

  Future<void> stopMusic() async {
    _musicActive = false;
    try {
      await _bgmPlayer.stop();
    } catch (_) {}
  }

  Future<void> _playSfx(Uint8List bytes) async {
    if (_muted) return;
    try {
      await _sfxPlayer.stop();
      await _sfxPlayer.setVolume(0.85);
      await _sfxPlayer.play(BytesSource(bytes));
    } catch (_) {}
  }

  void playSpawn() => _playSfx(_spawnWav);

  void playCatch(bool correct) =>
      _playSfx(correct ? _catchCorrectWav : _catchWrongWav);

  void playBurst(bool correct) =>
      _playSfx(correct ? _burstCorrectWav : _burstWrongWav);

  void playMiss() => _playSfx(_missWav);

  void playVictory({required bool isPerfect}) =>
      _playSfx(isPerfect ? _perfectVictoryWav : _victoryWav);

  void playWheelTick() => _playSfx(_wheelTickWav);

  void playEvolution() => _playSfx(_evolutionWav);

  void playXpTick(int stepIndex, int totalSteps) {
    final ratio = totalSteps > 1
        ? (stepIndex / (totalSteps - 1)).clamp(0.0, 1.0)
        : 1.0;
    final idx = (ratio * (_xpTickWavs.length - 1)).round().clamp(
          0,
          _xpTickWavs.length - 1,
        );
    _playSfx(_xpTickWavs[idx]);
  }

  void playXpComplete() => _playSfx(_xpCompleteWav);

  void playAvatarPreview() => _playSfx(_avatarPreviewWav);

  Future<void> dispose() async {
    _musicActive = false;
    try {
      await _bgmPlayer.dispose();
      await _sfxPlayer.dispose();
    } catch (_) {}
  }

  // ==================== PROCEDURAL PCM WAV SYNTHESIZERS ====================

  static Uint8List _encodeMonoWav(List<double> samples) {
    final byteCount = samples.length * 2;
    final buffer = ByteData(44 + byteCount);

    void writeAscii(int offset, String text) {
      for (var i = 0; i < text.length; i++) {
        buffer.setUint8(offset + i, text.codeUnitAt(i));
      }
    }

    writeAscii(0, 'RIFF');
    buffer.setUint32(4, 36 + byteCount, Endian.little);
    writeAscii(8, 'WAVE');
    writeAscii(12, 'fmt ');
    buffer.setUint32(16, 16, Endian.little); // PCM header size
    buffer.setUint16(20, 1, Endian.little); // PCM format
    buffer.setUint16(22, 1, Endian.little); // Mono
    buffer.setUint32(24, _sampleRate, Endian.little);
    buffer.setUint32(28, _sampleRate * 2, Endian.little); // Byte rate
    buffer.setUint16(32, 2, Endian.little); // Block align
    buffer.setUint16(34, 16, Endian.little); // Bits per sample
    writeAscii(36, 'data');
    buffer.setUint32(40, byteCount, Endian.little);

    for (var i = 0; i < samples.length; i++) {
      final clamped = samples[i].clamp(-1.0, 1.0);
      buffer.setInt16(44 + i * 2, (clamped * 32767).round(), Endian.little);
    }

    return buffer.buffer.asUint8List();
  }

  static Uint8List _buildAmbientLoopWav() {
    const melody = [
      523.25,
      659.25,
      783.99,
      659.25,
      587.33,
      783.99,
      880.0,
      783.99,
      523.25,
      659.25,
      987.77,
      783.99,
      659.25,
      587.33,
      523.25,
      392.0,
    ];
    const bass = [130.81, 146.83, 164.81, 196.0];
    const beatSec = 0.38;
    final totalSamples = (melody.length * beatSec * _sampleRate).round();
    final samples = List<double>.filled(totalSamples, 0.0);

    for (var i = 0; i < totalSamples; i++) {
      final t = i / _sampleRate;
      final beatIdx = (t / beatSec).floor().clamp(0, melody.length - 1);
      final localT = t - beatIdx * beatSec;
      final noteFreq = melody[beatIdx];
      final env = math.exp(-localT * 7.5) * math.min(1.0, localT / 0.015);
      final harp = math.sin(2 * math.pi * noteFreq * t) * env * 0.22;

      final barIdx = (beatIdx ~/ 4).clamp(0, bass.length - 1);
      final barLocalT = t - (barIdx * 4 * beatSec);
      final bassFreq = bass[barIdx];
      final bassEnv =
          math.exp(-barLocalT * 1.6) * math.min(1.0, barLocalT / 0.08);
      final pad = math.sin(2 * math.pi * bassFreq * t) * bassEnv * 0.16;

      samples[i] = harp + pad;
    }

    return _encodeMonoWav(samples);
  }

  static Uint8List _buildSpawnWav() {
    const dur = 0.16;
    final n = (dur * _sampleRate).round();
    final samples = List<double>.filled(n, 0.0);
    double phase = 0;
    for (var i = 0; i < n; i++) {
      final t = i / _sampleRate;
      final p = t / dur;
      final freq = 740 + 240 * p;
      phase += 2 * math.pi * freq / _sampleRate;
      final env = math.exp(-t * 22.0) * math.min(1.0, t / 0.01);
      samples[i] = math.sin(phase) * env * 0.35;
    }
    return _encodeMonoWav(samples);
  }

  static Uint8List _buildCatchWav({required bool correct}) {
    const dur = 0.36;
    final n = (dur * _sampleRate).round();
    final samples = List<double>.filled(n, 0.0);
    double plopPhase = 0;

    for (var i = 0; i < n; i++) {
      final t = i / _sampleRate;
      double v = 0;
      if (t < 0.16) {
        final freq = 340 + (t / 0.16) * 580;
        plopPhase += 2 * math.pi * freq / _sampleRate;
        final env = math.exp(-t * 16.0) * math.min(1.0, t / 0.01);
        v += math.sin(plopPhase) * env * 0.52;
      }
      if (correct && t >= 0.04) {
        final ct = t - 0.04;
        final env = math.exp(-ct * 9.5) * math.min(1.0, ct / 0.015);
        v += (math.sin(2 * math.pi * 523.25 * ct) +
                math.sin(2 * math.pi * 659.25 * ct) +
                math.sin(2 * math.pi * 783.99 * ct)) *
            env *
            0.16;
      } else if (!correct && t >= 0.06) {
        final wt = t - 0.06;
        final freq = 230 - (wt / 0.30) * 110;
        final env = math.exp(-wt * 9.0) * math.min(1.0, wt / 0.015);
        v += math.sin(2 * math.pi * freq * wt) * env * 0.4;
      }
      samples[i] = v;
    }
    return _encodeMonoWav(samples);
  }

  static Uint8List _buildBurstWav({required bool correct}) {
    const dur = 0.32;
    final n = (dur * _sampleRate).round();
    final samples = List<double>.filled(n, 0.0);
    final rng = math.Random(42);
    double popPhase = 0;

    for (var i = 0; i < n; i++) {
      final t = i / _sampleRate;
      double v = 0;
      if (t < 0.11) {
        final freq = 680 - (t / 0.11) * 520;
        popPhase += 2 * math.pi * freq / _sampleRate;
        final env = math.exp(-t * 28.0) * math.min(1.0, t / 0.006);
        v += math.sin(popPhase) * env * 0.58;
        v += (rng.nextDouble() * 2 - 1) * math.exp(-t * 32.0) * 0.18;
      }
      if (correct && t >= 0.04) {
        final ct = t - 0.04;
        final env = math.exp(-ct * 10.0) * math.min(1.0, ct / 0.015);
        v += math.sin(2 * math.pi * 987.77 * ct) * env * 0.28;
      } else if (!correct && t >= 0.06) {
        final wt = t - 0.06;
        final freq = 220 - (wt / 0.26) * 100;
        final env = math.exp(-wt * 10.0);
        v += math.sin(2 * math.pi * freq * wt) * env * 0.38;
      }
      samples[i] = v;
    }
    return _encodeMonoWav(samples);
  }

  static Uint8List _buildMissWav() {
    const dur = 0.28;
    final n = (dur * _sampleRate).round();
    final samples = List<double>.filled(n, 0.0);
    double phase = 0;
    for (var i = 0; i < n; i++) {
      final t = i / _sampleRate;
      final freq = 230 - (t / dur) * 115;
      phase += 2 * math.pi * freq / _sampleRate;
      final env = math.exp(-t * 10.5) * math.min(1.0, t / 0.012);
      samples[i] = math.sin(phase) * env * 0.48;
    }
    return _encodeMonoWav(samples);
  }

  static Uint8List _buildVictoryWav({required bool isPerfect}) {
    final notes = isPerfect
        ? const [523.25, 659.25, 783.99, 1046.5, 1318.5]
        : const [523.25, 659.25, 783.99, 1046.5];
    const step = 0.085;
    const tail = 0.45;
    final dur = notes.length * step + tail;
    final n = (dur * _sampleRate).round();
    final samples = List<double>.filled(n, 0.0);

    for (var idx = 0; idx < notes.length; idx++) {
      final startSample = (idx * step * _sampleRate).round();
      final freq = notes[idx];
      for (var i = startSample; i < n; i++) {
        final lt = (i - startSample) / _sampleRate;
        if (lt > tail) break;
        final env = math.exp(-lt * 6.5) * math.min(1.0, lt / 0.015);
        samples[i] += math.sin(2 * math.pi * freq * lt) * env * 0.26;
      }
    }
    return _encodeMonoWav(samples);
  }

  static Uint8List _buildWheelTickWav() {
    const dur = 0.055;
    final n = (dur * _sampleRate).round();
    final samples = List<double>.filled(n, 0.0);
    double phase = 0;
    for (var i = 0; i < n; i++) {
      final t = i / _sampleRate;
      final freq = 920 - (t / dur) * 280;
      phase += 2 * math.pi * freq / _sampleRate;
      final env = math.exp(-t * 48.0) * math.min(1.0, t / 0.005);
      samples[i] = math.sin(phase) * env * 0.28;
    }
    return _encodeMonoWav(samples);
  }

  static Uint8List _buildEvolutionWav() {
    const notes = [392.0, 523.25, 659.25, 783.99, 1046.5, 1318.5, 1567.98];
    const step = 0.075;
    const tail = 0.62;
    final dur = notes.length * step + tail;
    final n = (dur * _sampleRate).round();
    final samples = List<double>.filled(n, 0.0);

    for (var idx = 0; idx < notes.length; idx++) {
      final startSample = (idx * step * _sampleRate).round();
      final freq = notes[idx];
      for (var i = startSample; i < n; i++) {
        final lt = (i - startSample) / _sampleRate;
        if (lt > tail) break;
        final env = math.exp(-lt * 5.2) * math.min(1.0, lt / 0.015);
        samples[i] += math.sin(2 * math.pi * freq * lt) * env * 0.24;
      }
    }
    return _encodeMonoWav(samples);
  }

  static Uint8List _buildXpTickWav(double ratio) {
    const dur = 0.14;
    final n = (dur * _sampleRate).round();
    final samples = List<double>.filled(n, 0.0);
    final baseFreq = 523.25 * math.pow(2.0, ratio.clamp(0.0, 1.0));
    double phase = 0;
    for (var i = 0; i < n; i++) {
      final t = i / _sampleRate;
      final freq = baseFreq * (1.0 + 0.06 * (t / dur));
      phase += 2 * math.pi * freq / _sampleRate;
      final env = math.exp(-t * 24.0) * math.min(1.0, t / 0.008);
      samples[i] = math.sin(phase) * env * 0.36;
    }
    return _encodeMonoWav(samples);
  }

  static Uint8List _buildXpCompleteWav() {
    const notes = [1046.5, 1318.5];
    const step = 0.055;
    const tail = 0.34;
    final dur = notes.length * step + tail;
    final n = (dur * _sampleRate).round();
    final samples = List<double>.filled(n, 0.0);
    for (var idx = 0; idx < notes.length; idx++) {
      final startSample = (idx * step * _sampleRate).round();
      final freq = notes[idx];
      for (var i = startSample; i < n; i++) {
        final lt = (i - startSample) / _sampleRate;
        if (lt > tail) break;
        final env = math.exp(-lt * 9.0) * math.min(1.0, lt / 0.012);
        samples[i] += math.sin(2 * math.pi * freq * lt) * env * 0.30;
      }
    }
    return _encodeMonoWav(samples);
  }

  static Uint8List _buildAvatarPreviewWav() {
    const dur = 0.16;
    final n = (dur * _sampleRate).round();
    final samples = List<double>.filled(n, 0.0);
    double phase = 0;
    for (var i = 0; i < n; i++) {
      final t = i / _sampleRate;
      final freq = 660 + 330 * (t / dur);
      phase += 2 * math.pi * freq / _sampleRate;
      final env = math.exp(-t * 20.0) * math.min(1.0, t / 0.01);
      samples[i] = math.sin(phase) * env * 0.32;
    }
    return _encodeMonoWav(samples);
  }
}
