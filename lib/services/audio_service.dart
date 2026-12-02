import 'dart:io';
import 'dart:math';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

import 'storage.dart';

enum Sfx { pick, drop, merge1, merge2, merge3, merge4, rise, level, over, tap, hammer, combo }

/// Synthesises every sound effect and the music loop at startup, so the game
/// ships with no audio assets and nothing to license.
class AudioService {
  AudioService._();
  static final AudioService instance = AudioService._();

  static const _rate = 22050;
  final Map<Sfx, AudioPool> _pools = {};
  AudioPlayer? _music;
  bool _ready = false;

  Future<void> init() async {
    try {
      final dir = await getTemporaryDirectory();
      final ctx = AudioContextConfig(focus: AudioContextConfigFocus.mixWithOthers).build();
      await AudioPlayer.global.setAudioContext(ctx);
      for (final s in Sfx.values) {
        final f = File('${dir.path}/sfx_${s.name}.wav');
        await f.writeAsBytes(_wav(_synth(s)), flush: true);
        _pools[s] = await AudioPool.create(
          source: DeviceFileSource(f.path),
          maxPlayers: s.name.startsWith('merge') ? 4 : 2,
          audioContext: ctx,
        );
      }
      final m = File('${dir.path}/music_loop.wav');
      await m.writeAsBytes(_wav(_musicLoop()), flush: true);
      _music = AudioPlayer()
        ..setReleaseMode(ReleaseMode.loop)
        ..setVolume(0.35);
      await _music!.setSource(DeviceFileSource(m.path));
      _ready = true;
      if (Storage.instance.music) await _music!.resume();
    } catch (e) {
      debugPrint('Audio disabled: $e');
    }
  }

  void play(Sfx s, {double volume = 0.8}) {
    if (!_ready || !Storage.instance.sound) return;
    _pools[s]?.start(volume: volume);
  }

  void playMerge(int chain) {
    play(switch (chain) { 1 => Sfx.merge1, 2 => Sfx.merge2, 3 => Sfx.merge3, _ => Sfx.merge4 });
  }

  void haptic([bool heavy = false]) {
    if (!Storage.instance.haptics) return;
    heavy ? HapticFeedback.mediumImpact() : HapticFeedback.lightImpact();
  }

  Future<void> setMusic(bool on) async {
    Storage.instance.music = on;
    if (!_ready) return;
    on ? await _music?.resume() : await _music?.pause();
  }

  Future<void> pauseMusic() async => _music?.pause();
  Future<void> resumeMusic() async {
    if (_ready && Storage.instance.music) await _music?.resume();
  }

  // ---------------------------------------------------------------- synth --

  static Float64List _buf(double seconds) => Float64List((seconds * _rate).round());

  /// A soft bell/pluck: sine + octave partial with exponential decay.
  static void _note(Float64List out, double start, double dur, double freq,
      {double amp = 0.5, double decay = 8, double sweep = 0, double bright = 0.3}) {
    final s0 = (start * _rate).round();
    final n = (dur * _rate).round();
    var phase = 0.0;
    for (var i = 0; i < n && s0 + i < out.length; i++) {
      final t = i / _rate;
      final f = freq * (1 + sweep * t / dur);
      phase += 2 * pi * f / _rate;
      final attack = min(1.0, t / 0.004);
      final env = attack * exp(-decay * t);
      out[s0 + i] += amp * env * (sin(phase) + bright * sin(2 * phase) + 0.12 * sin(3 * phase));
    }
  }

  static Float64List _synth(Sfx s) {
    switch (s) {
      case Sfx.pick:
        final b = _buf(0.08);
        _note(b, 0, 0.08, 1320, amp: 0.35, decay: 50, sweep: 0.3);
        return b;
      case Sfx.drop:
        final b = _buf(0.14);
        _note(b, 0, 0.14, 210, amp: 0.8, decay: 28, sweep: -0.4, bright: 0.1);
        _note(b, 0, 0.05, 900, amp: 0.15, decay: 70);
        return b;
      case Sfx.merge1:
      case Sfx.merge2:
      case Sfx.merge3:
      case Sfx.merge4:
        final base = [523.25, 659.25, 783.99, 1046.5][s.index - Sfx.merge1.index];
        final b = _buf(0.3);
        _note(b, 0, 0.3, base, amp: 0.45, decay: 14, sweep: 0.15, bright: 0.4);
        _note(b, 0.035, 0.26, base * 1.5, amp: 0.25, decay: 16);
        return b;
      case Sfx.rise:
        final b = _buf(0.25);
        _note(b, 0, 0.25, 140, amp: 0.55, decay: 9, sweep: 0.7, bright: 0.5);
        return b;
      case Sfx.level:
        final b = _buf(1.1);
        const notes = [523.25, 659.25, 783.99, 1046.5, 1318.5];
        for (var i = 0; i < notes.length; i++) {
          _note(b, i * 0.11, 0.6, notes[i], amp: 0.35, decay: 5);
        }
        return b;
      case Sfx.over:
        final b = _buf(1.0);
        const notes = [392.0, 329.63, 261.63, 196.0];
        for (var i = 0; i < notes.length; i++) {
          _note(b, i * 0.16, 0.5, notes[i], amp: 0.4, decay: 6, bright: 0.15);
        }
        return b;
      case Sfx.tap:
        final b = _buf(0.06);
        _note(b, 0, 0.06, 880, amp: 0.3, decay: 60);
        return b;
      case Sfx.hammer:
        final b = _buf(0.3);
        final rng = Random(3);
        for (var i = 0; i < b.length; i++) {
          final t = i / _rate;
          b[i] = (rng.nextDouble() * 2 - 1) * 0.6 * exp(-22 * t);
        }
        _note(b, 0, 0.3, 120, amp: 0.7, decay: 15, sweep: -0.5);
        return b;
      case Sfx.combo:
        final b = _buf(0.5);
        _note(b, 0, 0.45, 783.99, amp: 0.3, decay: 8);
        _note(b, 0.08, 0.42, 987.77, amp: 0.3, decay: 8);
        _note(b, 0.16, 0.34, 1174.7, amp: 0.3, decay: 8);
        return b;
    }
  }

  /// Gentle 8-bar arpeggio loop (C – Am – F – G), ~9.6 s.
  static Float64List _musicLoop() {
    const beat = 0.3;
    const chords = [
      [261.63, 329.63, 392.0, 523.25],
      [220.0, 261.63, 329.63, 440.0],
      [174.61, 220.0, 261.63, 349.23],
      [196.0, 246.94, 293.66, 392.0],
    ];
    final b = _buf(beat * 32);
    for (var bar = 0; bar < 8; bar++) {
      final ch = chords[bar % 4];
      _note(b, bar * 4 * beat, beat * 4, ch[0] / 2, amp: 0.22, decay: 1.2, bright: 0.1);
      const pattern = [0, 1, 2, 3, 2, 1, 2, 3];
      for (var i = 0; i < 4; i++) {
        final idx = pattern[(bar * 4 + i) % pattern.length];
        _note(b, (bar * 4 + i) * beat, beat * 1.6, ch[idx], amp: 0.12, decay: 4, bright: 0.2);
      }
    }
    return b;
  }

  static Uint8List _wav(Float64List samples) {
    var peak = 0.0;
    for (final s in samples) {
      peak = max(peak, s.abs());
    }
    final gain = peak > 0.95 ? 0.95 / peak : 1.0;
    final dataLen = samples.length * 2;
    final bd = ByteData(44 + dataLen);
    void str(int o, String s) {
      for (var i = 0; i < s.length; i++) {
        bd.setUint8(o + i, s.codeUnitAt(i));
      }
    }

    str(0, 'RIFF');
    bd.setUint32(4, 36 + dataLen, Endian.little);
    str(8, 'WAVE');
    str(12, 'fmt ');
    bd.setUint32(16, 16, Endian.little);
    bd.setUint16(20, 1, Endian.little);
    bd.setUint16(22, 1, Endian.little);
    bd.setUint32(24, _rate, Endian.little);
    bd.setUint32(28, _rate * 2, Endian.little);
    bd.setUint16(32, 2, Endian.little);
    bd.setUint16(34, 16, Endian.little);
    str(36, 'data');
    bd.setUint32(40, dataLen, Endian.little);
    for (var i = 0; i < samples.length; i++) {
      final v = (samples[i] * gain * 32767).round().clamp(-32768, 32767);
      bd.setInt16(44 + i * 2, v, Endian.little);
    }
    return bd.buffer.asUint8List();
  }
}
