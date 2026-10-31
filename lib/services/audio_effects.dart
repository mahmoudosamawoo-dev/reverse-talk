import 'dart:io';
import 'dart:math';
import 'dart:typed_data';
import 'sound_synth.dart';

enum VoiceFilter {
  normal,    // بدون فلتر
  chipmunk,  // سنجاب (هيليوم سريع ورفيع)
  monster,   // وحش (صوت عميق وضخم)
  robot,     // روبوت (تقطيع رنيني)
  alien,     // فضائي (صدى وتردد فضائي)
}

class AudioEffects {
  /// Applies a selected [VoiceFilter] to a 16-bit mono WAV file
  static Future<String> applyFilter({
    required String inputPath,
    required String outputPath,
    required VoiceFilter filter,
  }) async {
    if (filter == VoiceFilter.normal) {
      // Just copy
      await File(inputPath).copy(outputPath);
      return outputPath;
    }

    final bytes = await File(inputPath).readAsBytes();
    if (bytes.length <= 44) {
      await File(inputPath).copy(outputPath);
      return outputPath;
    }

    final byteData = ByteData.sublistView(bytes);
    final dataSize = bytes.length - 44;
    final totalSamples = dataSize ~/ 2;

    // Read samples
    final samples = Int16List(totalSamples);
    for (int i = 0; i < totalSamples; i++) {
      samples[i] = byteData.getInt16(44 + i * 2, Endian.little);
    }

    Int16List processedSamples;

    switch (filter) {
      case VoiceFilter.chipmunk:
        processedSamples = _applyPitchShift(samples, 1.45);
        break;
      case VoiceFilter.monster:
        processedSamples = _applyPitchShift(samples, 0.72);
        break;
      case VoiceFilter.robot:
        processedSamples = _applyRingModulation(samples, 45.0);
        break;
      case VoiceFilter.alien:
        processedSamples = _applyAlienEcho(samples);
        break;
      case VoiceFilter.normal:
        processedSamples = samples;
        break;
    }

    // Write new WAV
    final outBytes = _createWav(processedSamples);
    await File(outputPath).writeAsBytes(outBytes, flush: true);
    return outputPath;
  }

  /// Linear interpolation pitch shift by resampling
  static Int16List _applyPitchShift(Int16List input, double speedFactor) {
    final newLength = (input.length / speedFactor).round();
    final output = Int16List(newLength);

    for (int i = 0; i < newLength; i++) {
      final srcIndex = i * speedFactor;
      final idx0 = srcIndex.floor();
      final idx1 = min(idx0 + 1, input.length - 1);
      final frac = srcIndex - idx0;

      if (idx0 < input.length) {
        final s0 = input[idx0];
        final s1 = input[idx1];
        final val = (s0 * (1.0 - frac) + s1 * frac).round();
        output[i] = val.clamp(-32768, 32767);
      }
    }

    return output;
  }

  /// Ring modulation creates an authentic metallic robot voice
  static Int16List _applyRingModulation(Int16List input, double modFreq) {
    final output = Int16List(input.length);
    const sampleRate = 44100.0;

    for (int i = 0; i < input.length; i++) {
      final t = i / sampleRate;
      final carrier = 0.4 + 0.6 * sin(2 * pi * modFreq * t);
      final sample = (input[i] * carrier).round();
      output[i] = sample.clamp(-32768, 32767);
    }

    return output;
  }

  /// Multi-tap delayed echo with slight feedback for an alien effect
  static Int16List _applyAlienEcho(Int16List input) {
    final delay = (44100 * 0.08).round(); // 80ms delay
    final output = Int16List(input.length);

    for (int i = 0; i < input.length; i++) {
      double sample = input[i].toDouble();
      if (i >= delay) {
        sample += input[i - delay] * 0.45;
      }
      if (i >= delay * 2) {
        sample += input[i - delay * 2] * 0.25;
      }
      // slight robotic flutter
      sample *= (0.8 + 0.2 * sin(2 * pi * 30 * (i / 44100.0)));
      output[i] = sample.round().clamp(-32768, 32767);
    }

    return output;
  }

  static Uint8List _createWav(Int16List samples) {
    final dataSize = samples.length * 2;
    final totalSize = 44 + dataSize;
    final buffer = ByteData(totalSize);

    final header = SoundSynth.createWavHeader(dataSize);
    for (int i = 0; i < 44; i++) {
      buffer.setUint8(i, header[i]);
    }

    for (int i = 0; i < samples.length; i++) {
      buffer.setInt16(44 + i * 2, samples[i], Endian.little);
    }

    return buffer.buffer.asUint8List();
  }
}
