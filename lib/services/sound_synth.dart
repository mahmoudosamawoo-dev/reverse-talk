import 'dart:math';
import 'dart:typed_data';

class SoundSynth {
  static const int sampleRate = 44100;

  /// Creates a standard 44-byte WAV header for 16-bit mono PCM.
  static Uint8List createWavHeader(int dataLength) {
    final byteData = ByteData(44);
    // RIFF header
    byteData.setUint8(0, 0x52); // R
    byteData.setUint8(1, 0x49); // I
    byteData.setUint8(2, 0x46); // F
    byteData.setUint8(3, 0x46); // F
    byteData.setUint32(4, 36 + dataLength, Endian.little);
    byteData.setUint8(8, 0x57);  // W
    byteData.setUint8(9, 0x41);  // A
    byteData.setUint8(10, 0x56); // V
    byteData.setUint8(11, 0x45); // E

    // fmt subchunk
    byteData.setUint8(12, 0x66); // f
    byteData.setUint8(13, 0x6D); // m
    byteData.setUint8(14, 0x74); // t
    byteData.setUint8(15, 0x20); // ' '
    byteData.setUint32(16, 16, Endian.little); // Subchunk1Size
    byteData.setUint16(20, 1, Endian.little);  // PCM format
    byteData.setUint16(22, 1, Endian.little);  // 1 Channel (Mono)
    byteData.setUint32(24, sampleRate, Endian.little);
    byteData.setUint32(28, sampleRate * 2, Endian.little); // Byte rate
    byteData.setUint16(32, 2, Endian.little);  // Block align
    byteData.setUint16(34, 16, Endian.little); // Bits per sample

    // data subchunk
    byteData.setUint8(36, 0x64); // d
    byteData.setUint8(37, 0x61); // a
    byteData.setUint8(38, 0x74); // t
    byteData.setUint8(39, 0x61); // a
    byteData.setUint32(40, dataLength, Endian.little);

    return byteData.buffer.asUint8List();
  }

  /// Synthesizes a recording beep sound.
  static Uint8List generateBeep() {
    const duration = 0.12; // seconds
    final totalSamples = (sampleRate * duration).toInt();
    final dataSize = totalSamples * 2;
    final buffer = ByteData(44 + dataSize);

    // Header
    final header = createWavHeader(dataSize);
    for (int i = 0; i < 44; i++) {
      buffer.setUint8(i, header[i]);
    }

    // Sine tone with envelope
    const freq = 880.0;
    for (int i = 0; i < totalSamples; i++) {
      final t = i / sampleRate;
      final envelope = (1.0 - (i / totalSamples)).clamp(0.0, 1.0);
      final sample = (sin(2 * pi * freq * t) * envelope * 24000).toInt();
      buffer.setInt16(44 + i * 2, sample.clamp(-32768, 32767), Endian.little);
    }

    return buffer.buffer.asUint8List();
  }

  /// Synthesizes a reverse swoosh / sci-fi rewind sound effect.
  static Uint8List generateReverseWhoosh() {
    const duration = 0.35; // seconds
    final totalSamples = (sampleRate * duration).toInt();
    final dataSize = totalSamples * 2;
    final buffer = ByteData(44 + dataSize);

    final header = createWavHeader(dataSize);
    for (int i = 0; i < 44; i++) {
      buffer.setUint8(i, header[i]);
    }

    // Upward pitch sweep (exponential sweep like a tape rewinding)
    for (int i = 0; i < totalSamples; i++) {
      final progress = i / totalSamples;
      final freq = 200.0 + 1400.0 * pow(progress, 2);
      final envelope = sin(pi * progress); // smooth rise and fall
      final sample = (sin(2 * pi * freq * (i / sampleRate)) * envelope * 22000).toInt();
      buffer.setInt16(44 + i * 2, sample.clamp(-32768, 32767), Endian.little);
    }

    return buffer.buffer.asUint8List();
  }

  /// Synthesizes a victorious chime (arpeggio C5 -> E5 -> G5 -> C6).
  static Uint8List generateSuccessChime() {
    const duration = 0.45; // seconds
    final totalSamples = (sampleRate * duration).toInt();
    final dataSize = totalSamples * 2;
    final buffer = ByteData(44 + dataSize);

    final header = createWavHeader(dataSize);
    for (int i = 0; i < 44; i++) {
      buffer.setUint8(i, header[i]);
    }

    final notes = [523.25, 659.25, 783.99, 1046.50]; // C5, E5, G5, C6
    for (int i = 0; i < totalSamples; i++) {
      final progress = i / totalSamples;
      final noteIndex = (progress * notes.length).toInt().clamp(0, notes.length - 1);
      final freq = notes[noteIndex];
      final envelope = (1.0 - (progress % (1.0 / notes.length)) * notes.length).clamp(0.0, 1.0);
      final sample = (sin(2 * pi * freq * (i / sampleRate)) * envelope * 20000).toInt();
      buffer.setInt16(44 + i * 2, sample.clamp(-32768, 32767), Endian.little);
    }

    return buffer.buffer.asUint8List();
  }

  /// Synthesizes a ticking clock sound for the Time Bomb
  static Uint8List generateTick() {
    const duration = 0.06;
    final totalSamples = (sampleRate * duration).toInt();
    final dataSize = totalSamples * 2;
    final buffer = ByteData(44 + dataSize);

    final header = createWavHeader(dataSize);
    for (int i = 0; i < 44; i++) {
      buffer.setUint8(i, header[i]);
    }

    const freq = 1400.0;
    for (int i = 0; i < totalSamples; i++) {
      final envelope = exp(-i / 150.0);
      final sample = (sin(2 * pi * freq * (i / sampleRate)) * envelope * 28000).toInt();
      buffer.setInt16(44 + i * 2, sample.clamp(-32768, 32767), Endian.little);
    }

    return buffer.buffer.asUint8List();
  }

  /// Synthesizes a bomb explosion / buzzer boom
  static Uint8List generateExplosion() {
    const duration = 0.7;
    final totalSamples = (sampleRate * duration).toInt();
    final dataSize = totalSamples * 2;
    final buffer = ByteData(44 + dataSize);

    final header = createWavHeader(dataSize);
    for (int i = 0; i < 44; i++) {
      buffer.setUint8(i, header[i]);
    }

    final rand = Random();
    for (int i = 0; i < totalSamples; i++) {
      final progress = i / totalSamples;
      final envelope = exp(-progress * 4.5);
      final lowSine = sin(2 * pi * (90.0 - progress * 40.0) * (i / sampleRate));
      final noise = (rand.nextDouble() * 2.0 - 1.0) * 0.45;
      final sample = ((lowSine * 0.6 + noise) * envelope * 30000).toInt();
      buffer.setInt16(44 + i * 2, sample.clamp(-32768, 32767), Endian.little);
    }

    return buffer.buffer.asUint8List();
  }
}
