import 'dart:io';
import 'dart:math';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

import 'storage.dart';

enum Sfx {
  pick,
  drop,
  merge1,
  merge2,
  merge3,
  merge4,
  rise,
  level,
  over,
  tap,
  hammer,
  combo,
  coin,
  star,
  whoosh,
  celebrate,
}

/// Synthesises every sound effect and the music loop at startup (in a
/// background isolate), so the game ships with no audio files to license.
class AudioService {
  AudioService._();
  static final AudioService instance = AudioService._();

  final Map<Sfx, AudioPool> _pools = {};
  AudioPlayer? _music;
  bool _ready = false;

  Future<void> init() async {
    if (_ready) return;
    try {
      final dir = await getTemporaryDirectory();
      final wavs = await compute(_renderAll, 0);
      final ctx = AudioContextConfig(focus: AudioContextConfigFocus.mixWithOthers).build();
      await AudioPlayer.global.setAudioContext(ctx);
      for (final s in Sfx.values) {
        final f = File('${dir.path}/sfx2_${s.name}.wav');
        await f.writeAsBytes(wavs[s.name]!, flush: true);
        _pools[s] = await AudioPool.create(
          source: DeviceFileSource(f.path),
          maxPlayers: s.name.startsWith('merge') || s == Sfx.coin ? 4 : 2,
          audioContext: ctx,
        );
      }
      final m = File('${dir.path}/music2_loop.wav');
      await m.writeAsBytes(wavs['music']!, flush: true);
      _music = AudioPlayer();
      await _music!.setReleaseMode(ReleaseMode.loop);
      await _music!.setVolume(0.32);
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
}

// =================================================================== synth ==
// Top-level so it can run inside `compute`.

const int _rate = 22050;

Map<String, Uint8List> _renderAll(int _) {
  return {
    for (final s in Sfx.values) s.name: _wav(_synth(s)),
    'music': _wav(_musicLoop()),
  };
}

Float64List _buf(double seconds) => Float64List((seconds * _rate).round());

double _midi(num n) => 440.0 * pow(2, (n - 69) / 12);

/// Additive tone with ADSR-ish envelope, optional pitch sweep and vibrato.
void _tone(
  Float64List out,
  double start,
  double dur,
  double freq, {
  double amp = 0.5,
  double attack = 0.005,
  double decay = 6,
  double sweep = 0,
  List<double> partials = const [1, 0.35, 0.12],
  double detune = 0,
  double vibrato = 0,
}) {
  final s0 = (start * _rate).round();
  final n = (dur * _rate).round();
  final phases = List.filled(partials.length * (detune > 0 ? 2 : 1), 0.0);
  for (var i = 0; i < n && s0 + i < out.length; i++) {
    final t = i / _rate;
    final f = freq * (1 + sweep * t / dur) * (1 + vibrato * sin(2 * pi * 5.5 * t));
    final env = min(1.0, t / attack) * exp(-decay * t) * min(1.0, (dur - t) / 0.02);
    var v = 0.0;
    for (var p = 0; p < partials.length; p++) {
      final pf = f * (p + 1);
      phases[p] += 2 * pi * pf / _rate;
      v += partials[p] * sin(phases[p]);
      if (detune > 0) {
        final q = partials.length + p;
        phases[q] += 2 * pi * pf * (1 + detune) / _rate;
        v += partials[p] * sin(phases[q]);
      }
    }
    out[s0 + i] += amp * env * v / (detune > 0 ? 2 : 1);
  }
}

void _noise(Float64List out, double start, double dur, {double amp = 0.3, double decay = 30, int seed = 1, double tone = 0.0}) {
  final rng = Random(seed);
  final s0 = (start * _rate).round();
  final n = (dur * _rate).round();
  var lp = 0.0;
  for (var i = 0; i < n && s0 + i < out.length; i++) {
    final t = i / _rate;
    final w = rng.nextDouble() * 2 - 1;
    lp += (w - lp) * (1 - tone); // tone>0 darkens
    out[s0 + i] += amp * exp(-decay * t) * (tone > 0 ? lp : w - lp * 0.6);
  }
}

/// Small Schroeder-style reverb (parallel combs) for a sense of space.
Float64List _reverb(Float64List dry, {double mix = 0.22, double room = 0.78}) {
  const delays = [1116, 1188, 1277, 1356];
  final wet = Float64List(dry.length);
  for (final d0 in delays) {
    final d = (d0 * _rate / 44100).round();
    final buf = Float64List(d);
    var idx = 0;
    var lp = 0.0;
    for (var i = 0; i < dry.length; i++) {
      final y = buf[idx];
      lp = y * 0.6 + lp * 0.4;
      buf[idx] = dry[i] + lp * room;
      wet[i] += y / delays.length;
      idx = (idx + 1) % d;
    }
  }
  for (var i = 0; i < dry.length; i++) {
    wet[i] = dry[i] * (1 - mix) + wet[i] * mix * 2.2;
  }
  return wet;
}

Float64List _synth(Sfx s) {
  switch (s) {
    case Sfx.pick:
      final b = _buf(0.12);
      _tone(b, 0, 0.1, 1200, amp: 0.3, decay: 45, sweep: 0.5, partials: const [1, 0.2]);
      return _reverb(b, mix: 0.15);
    case Sfx.drop:
      final b = _buf(0.3);
      _tone(b, 0, 0.22, 170, amp: 0.8, decay: 22, sweep: -0.45, partials: const [1, 0.3, 0.1]);
      _noise(b, 0, 0.05, amp: 0.25, decay: 90, seed: 2, tone: 0.7);
      _tone(b, 0.005, 0.06, 1400, amp: 0.08, decay: 80);
      return _reverb(b, mix: 0.12);
    case Sfx.merge1:
    case Sfx.merge2:
    case Sfx.merge3:
    case Sfx.merge4:
      final step = s.index - Sfx.merge1.index;
      final root = 72 + [0, 4, 7, 12][step];
      final b = _buf(0.6);
      _tone(b, 0, 0.35, _midi(root), amp: 0.42, decay: 11, sweep: 0.06,
          partials: const [1, 0.5, 0.18, 0.08]);
      _tone(b, 0.045, 0.32, _midi(root + 7), amp: 0.22, decay: 12, partials: const [1, 0.2]);
      // Sparkle tail grows with the chain.
      for (var k = 0; k <= step; k++) {
        _tone(b, 0.08 + k * 0.04, 0.2, _midi(root + 19 + k * 2), amp: 0.08, decay: 20,
            partials: const [1]);
      }
      _noise(b, 0, 0.03, amp: 0.12, decay: 120, seed: 5);
      return _reverb(b, mix: 0.25);
    case Sfx.rise:
      final b = _buf(0.45);
      _tone(b, 0, 0.35, 95, amp: 0.5, attack: 0.04, decay: 7, sweep: 0.9, partials: const [1, 0.5, 0.3]);
      _noise(b, 0, 0.35, amp: 0.1, decay: 8, seed: 7, tone: 0.92);
      return _reverb(b, mix: 0.2);
    case Sfx.level:
      final b = _buf(1.8);
      const notes = [72, 76, 79, 84, 88];
      for (var i = 0; i < notes.length; i++) {
        _tone(b, i * 0.09, 0.9, _midi(notes[i]), amp: 0.3, decay: 3.5, partials: const [1, 0.4, 0.15]);
      }
      for (final n in [60, 64, 67, 72]) {
        _tone(b, 0.45, 1.3, _midi(n), amp: 0.13, attack: 0.03, decay: 1.8, detune: 0.004);
      }
      return _reverb(b, mix: 0.3);
    case Sfx.over:
      final b = _buf(1.6);
      const notes = [67, 63, 60, 55];
      for (var i = 0; i < notes.length; i++) {
        _tone(b, i * 0.2, 0.8, _midi(notes[i]), amp: 0.35, decay: 3.5, vibrato: 0.004,
            partials: const [1, 0.25, 0.1]);
      }
      return _reverb(b, mix: 0.3);
    case Sfx.tap:
      final b = _buf(0.08);
      _tone(b, 0, 0.06, 900, amp: 0.25, decay: 70, partials: const [1, 0.3]);
      return b;
    case Sfx.hammer:
      final b = _buf(0.5);
      _noise(b, 0, 0.35, amp: 0.55, decay: 18, seed: 3);
      _tone(b, 0, 0.3, 110, amp: 0.7, decay: 14, sweep: -0.55);
      for (var k = 0; k < 5; k++) {
        _tone(b, 0.05 + k * 0.035, 0.08, 1800 + k * 300, amp: 0.05, decay: 50);
      }
      return _reverb(b, mix: 0.18);
    case Sfx.combo:
      final b = _buf(0.9);
      for (var i = 0; i < 4; i++) {
        _tone(b, i * 0.06, 0.5, _midi(79 + [0, 4, 7, 12][i]), amp: 0.25, decay: 6);
      }
      _noise(b, 0, 0.4, amp: 0.05, decay: 10, seed: 11);
      return _reverb(b, mix: 0.28);
    case Sfx.coin:
      final b = _buf(0.5);
      _tone(b, 0, 0.08, _midi(88), amp: 0.3, decay: 30, partials: const [1, 0.1]);
      _tone(b, 0.07, 0.35, _midi(95), amp: 0.3, decay: 9, partials: const [1, 0.15, 0.05]);
      return _reverb(b, mix: 0.2);
    case Sfx.star:
      final b = _buf(0.8);
      _tone(b, 0, 0.6, _midi(84), amp: 0.3, decay: 5, vibrato: 0.006, partials: const [1, 0.3, 0.2, 0.1]);
      _tone(b, 0.05, 0.5, _midi(91), amp: 0.15, decay: 6);
      return _reverb(b, mix: 0.3);
    case Sfx.whoosh:
      final b = _buf(0.35);
      final rng = Random(9);
      var lp = 0.0;
      for (var i = 0; i < b.length; i++) {
        final t = i / b.length;
        final cutoff = 0.05 + 0.4 * sin(pi * t);
        lp += ((rng.nextDouble() * 2 - 1) - lp) * cutoff;
        b[i] = lp * 0.5 * sin(pi * t);
      }
      return b;
    case Sfx.celebrate:
      final b = _buf(2.6);
      const mel = [72, 76, 79, 84, 79, 84, 88];
      const times = [0.0, 0.12, 0.24, 0.36, 0.6, 0.72, 0.9];
      for (var i = 0; i < mel.length; i++) {
        _tone(b, times[i], 0.9, _midi(mel[i]), amp: 0.28, decay: 3, partials: const [1, 0.45, 0.2]);
      }
      for (final n in [48, 60, 64, 67, 72]) {
        _tone(b, 0.9, 1.6, _midi(n), amp: 0.12, attack: 0.05, decay: 1.4, detune: 0.005);
      }
      for (var k = 0; k < 10; k++) {
        _tone(b, 1.0 + k * 0.08, 0.25, _midi(96 + (k % 3) * 3), amp: 0.04, decay: 15);
      }
      return _reverb(b, mix: 0.32);
  }
}

/// ~29 s relaxed loop: warm pads, plucked arpeggios, soft bass, light
/// percussion and a pentatonic melody that answers itself.
Float64List _musicLoop() {
  const bpm = 100.0;
  const beat = 60 / bpm; // 0.6 s
  const bars = 12;
  // I – V – vi – IV | IV – V – iii – vi | ii – V – I – I  (C major)
  const chords = [
    [48, 60, 64, 67], [43, 59, 62, 67], [45, 60, 64, 69], [41, 60, 65, 69],
    [41, 60, 65, 69], [43, 59, 62, 67], [40, 59, 64, 67], [45, 60, 64, 69],
    [38, 62, 65, 69], [43, 59, 62, 67], [48, 60, 64, 67], [48, 60, 64, 72],
  ];
  final b = _buf(beat * 4 * bars + 0.01);
  final rng = Random(42);
  const penta = [72, 74, 76, 79, 81, 84];
  for (var bar = 0; bar < bars; bar++) {
    final ch = chords[bar];
    final t0 = bar * 4 * beat;
    // Pad.
    for (final n in ch.sublist(1)) {
      _tone(b, t0, beat * 4.2, _midi(n), amp: 0.045, attack: 0.5, decay: 0.25,
          detune: 0.006, partials: const [1, 0.25, 0.08]);
    }
    // Bass: root on 1, fifth on 3.
    _tone(b, t0, beat * 1.8, _midi(ch[0]), amp: 0.2, attack: 0.01, decay: 2.2, partials: const [1, 0.5, 0.2]);
    _tone(b, t0 + beat * 2, beat * 1.8, _midi(ch[0] + 7), amp: 0.14, attack: 0.01, decay: 2.2,
        partials: const [1, 0.5, 0.2]);
    // Arpeggio in eighths.
    const pat = [1, 2, 3, 2, 3, 1, 2, 3];
    for (var e = 0; e < 8; e++) {
      _tone(b, t0 + e * beat / 2, beat, _midi(ch[pat[e]] + 12), amp: 0.05, decay: 7,
          partials: const [1, 0.3, 0.1]);
    }
    // Hats on off-beats, soft kick on 1 and 3.
    for (var q = 0; q < 4; q++) {
      _noise(b, t0 + q * beat + beat / 2, 0.05, amp: 0.035, decay: 80, seed: bar * 4 + q);
      if (q.isEven) _tone(b, t0 + q * beat, 0.18, 65, amp: 0.22, decay: 20, sweep: -0.5, partials: const [1]);
    }
    // Melody on alternating phrases.
    if (bar % 4 == 1 || bar % 4 == 2 || bar >= 9) {
      for (var q = 0; q < 4; q++) {
        if (rng.nextDouble() < 0.3) continue;
        final note = penta[rng.nextInt(penta.length)];
        _tone(b, t0 + q * beat, beat * 1.4, _midi(note), amp: 0.065, attack: 0.02, decay: 2.5,
            vibrato: 0.003, partials: const [1, 0.15, 0.05]);
      }
    }
  }
  return _reverb(b, mix: 0.3, room: 0.82);
}

Uint8List _wav(Float64List samples) {
  var peak = 0.0;
  for (final s in samples) {
    peak = max(peak, s.abs());
  }
  final gain = peak > 0.9 ? 0.9 / peak : 1.0;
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
