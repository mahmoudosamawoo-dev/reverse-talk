import 'dart:math';
import 'dart:typed_data';
import 'audio_engine.dart';

/// Renders the UI cues as tiny 16-bit mono WAV files, so the app ships
/// no audio assets.
class ToneSynth {
  static const sampleRate = 44100;

  static List<(double, int)> notes(Cue cue) => switch (cue) {
        Cue.start => const [(880.0, 90)],
        Cue.stop => const [(587.0, 90)],
        Cue.success => const [(660.0, 100), (990.0, 170)],
      };

  static Duration duration(Cue cue) =>
      Duration(milliseconds: notes(cue).fold(0, (sum, n) => sum + n.$2));

  static Uint8List render(Cue cue, {double gain = 0.3}) {
    final samples = <int>[];
    for (final (hz, ms) in notes(cue)) {
      final n = sampleRate * ms ~/ 1000;
      final attack = (sampleRate * 0.005).round();
      for (var i = 0; i < n; i++) {
        final env = i < attack
            ? i / attack
            : pow(1 - (i - attack) / (n - attack), 2).toDouble();
        samples.add(
            (sin(2 * pi * hz * i / sampleRate) * env * gain * 32767).round());
      }
    }
    return wav(samples);
  }

  static Uint8List wav(List<int> samples) {
    final dataLen = samples.length * 2;
    final b = ByteData(44 + dataLen);
    void tag(int at, String s) {
      for (var i = 0; i < 4; i++) {
        b.setUint8(at + i, s.codeUnitAt(i));
      }
    }

    tag(0, 'RIFF');
    b.setUint32(4, 36 + dataLen, Endian.little);
    tag(8, 'WAVE');
    tag(12, 'fmt ');
    b.setUint32(16, 16, Endian.little);
    b.setUint16(20, 1, Endian.little); // PCM
    b.setUint16(22, 1, Endian.little); // mono
    b.setUint32(24, sampleRate, Endian.little);
    b.setUint32(28, sampleRate * 2, Endian.little);
    b.setUint16(32, 2, Endian.little);
    b.setUint16(34, 16, Endian.little);
    tag(36, 'data');
    b.setUint32(40, dataLen, Endian.little);
    for (var i = 0; i < samples.length; i++) {
      b.setInt16(44 + i * 2, samples[i], Endian.little);
    }
    return b.buffer.asUint8List();
  }
}
