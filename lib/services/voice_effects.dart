
import 'dart:typed_data';

/// Voice effects that transform audio samples: robot, chipmunk, deep, echo.
/// All effects work on raw 16-bit PCM WAV data (the format AudioManager produces).
class VoiceEffects {
  /// Applies a robot/vocoder effect by quantizing pitch and adding metallic texture.
  static Uint8List robot(Uint8List wavBytes) {
    final data = _extractData(wavBytes);
    final samples = _bytesToSamples(data);
    
    // Simple ring modulation: multiply by a carrier wave
    const carrierFreq = 200;
    const sampleRate = 44100;
    for (int i = 0; i < samples.length; i++) {
      final carrier = (i * carrierFreq * 2 * 3.14159 / sampleRate);
      final mod = (samples[i] * (0.5 + 0.5 * Math.sin(carrier))).round();
      samples[i] = mod.clamp(-32768, 32767);
    }
    
    return _rebuildWav(wavBytes, _samplesToBytes(samples));
  }

  /// Chipmunk: pitch up by resampling (play at half speed, then speed up playback).
  static Uint8List chipmunk(Uint8List wavBytes) {
    final data = _extractData(wavBytes);
    final samples = _bytesToSamples(data);
    
    // Subsample every other frame to double pitch
    final shifted = <int>[];
    for (int i = 0; i < samples.length; i += 2) {
      shifted.add(samples[i]);
    }
    
    return _rebuildWav(wavBytes, _samplesToBytes(shifted));
  }

  /// Deep voice: pitch down (subsample at double rate, then slow playback).
  static Uint8List deep(Uint8List wavBytes) {
    final data = _extractData(wavBytes);
    final samples = _bytesToSamples(data);
    
    // Interpolate to double the sample count (half speed)
    final shifted = <int>[];
    for (int i = 0; i < samples.length - 1; i++) {
      shifted.add(samples[i]);
      shifted.add(((samples[i] + samples[i + 1]) / 2).round());
    }
    shifted.add(samples.last);
    
    return _rebuildWav(wavBytes, _samplesToBytes(shifted));
  }

  /// Echo: repeat the signal with decay after a delay.
  static Uint8List echo(Uint8List wavBytes) {
    final data = _extractData(wavBytes);
    final samples = _bytesToSamples(data);
    
    const sampleRate = 44100;
    const delayMs = 150;
    const decay = 0.5;
    final delaySamples = (sampleRate * delayMs / 1000).round();
    
    final echoed = List<int>.from(samples);
    for (int i = delaySamples; i < echoed.length; i++) {
      echoed[i] = (echoed[i] + samples[i - delaySamples] * decay).round().clamp(-32768, 32767);
    }
    
    return _rebuildWav(wavBytes, _samplesToBytes(echoed));
  }

  /// Slow motion: stretch samples without changing pitch (simple repeat).
  static Uint8List slowMo(Uint8List wavBytes) {
    final data = _extractData(wavBytes);
    final samples = _bytesToSamples(data);
    
    // Repeat each sample to stretch 2x
    final stretched = <int>[];
    for (final s in samples) {
      stretched.add(s);
      stretched.add(s);
    }
    
    return _rebuildWav(wavBytes, _samplesToBytes(stretched));
  }

  // ------------------------------------------------------------------ helpers

  static Uint8List _extractData(Uint8List wav) {
    if (wav.length < 44) throw Exception('Invalid WAV');
    int offset = 12;
    final bd = ByteData.sublistView(wav);
    while (offset + 8 <= wav.length) {
      final id = String.fromCharCodes(wav.sublist(offset, offset + 4));
      final size = bd.getUint32(offset + 4, Endian.little);
      if (id == 'data') {
        final start = offset + 8;
        final end = (start + size).clamp(0, wav.length);
        return wav.sublist(start, end);
      }
      offset += 8 + size;
      if (size % 2 != 0) offset++;
    }
    return wav.sublist(44);
  }

  static List<int> _bytesToSamples(Uint8List data) {
    final samples = <int>[];
    final bd = ByteData.sublistView(data);
    for (int i = 0; i + 1 < data.length; i += 2) {
      samples.add(bd.getInt16(i, Endian.little));
    }
    return samples;
  }

  static Uint8List _samplesToBytes(List<int> samples) {
    final bytes = Uint8List(samples.length * 2);
    final bd = ByteData.sublistView(bytes);
    for (int i = 0; i < samples.length; i++) {
      bd.setInt16(i * 2, samples[i].clamp(-32768, 32767), Endian.little);
    }
    return bytes;
  }

  static Uint8List _rebuildWav(Uint8List original, Uint8List newData) {
    final header = original.sublist(0, 44);
    final bd = ByteData.sublistView(header);
    bd.setUint32(4, 36 + newData.length, Endian.little);
    bd.setUint32(40, newData.length, Endian.little);
    return Uint8List.fromList([...header, ...newData]);
  }
}

/// Stub Math class for sin (dart:math import avoided to keep this pure).
class Math {
  static double sin(double x) {
    // Taylor series: sin(x) ≈ x - x³/6 + x⁵/120 (works for small x)
    final x2 = x * x;
    return x - (x * x2) / 6 + (x * x2 * x2) / 120;
  }
}
