import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

enum VoiceEffectType {
  normal,
  chipmunk,
  deep,
  robot,
  echo,
}

extension VoiceEffectExtension on VoiceEffectType {
  String get label {
    switch (this) {
      case VoiceEffectType.normal:
        return 'طبيعي';
      case VoiceEffectType.chipmunk:
        return 'كرتوني سريع';
      case VoiceEffectType.deep:
        return 'عملاق عميق';
      case VoiceEffectType.robot:
        return 'روبوت فضائي';
      case VoiceEffectType.echo:
        return 'صدى صوت';
    }
  }

  double get playbackRate {
    switch (this) {
      case VoiceEffectType.chipmunk:
        return 1.35;
      case VoiceEffectType.deep:
        return 0.75;
      default:
        return 1.0;
    }
  }

  bool get requiresPcmProcessing =>
      this == VoiceEffectType.robot || this == VoiceEffectType.echo;
}

class AudioEffectsService {
  /// Generates a modified WAV file applying the requested [effect].
  /// If the effect only requires playback rate change, returns the original [inputPath].
  static Future<String> getAudioWithEffect({
    required String inputPath,
    required VoiceEffectType effect,
    required String outputKey,
  }) async {
    if (!effect.requiresPcmProcessing) {
      return inputPath;
    }

    final inputFile = File(inputPath);
    if (!await inputFile.exists()) {
      return inputPath;
    }

    final tempDir = inputFile.parent;
    final effectName = effect == VoiceEffectType.robot ? 'robot' : 'echo';
    final outputPath = '${tempDir.path}/${outputKey}_$effectName.wav';

    final outputFile = File(outputPath);
    if (await outputFile.exists()) {
      return outputPath;
    }

    final bytes = await inputFile.readAsBytes();
    final processedBytes = effect == VoiceEffectType.robot
        ? applyRobotEffect(bytes)
        : applyEchoEffect(bytes);

    await outputFile.writeAsBytes(processedBytes, flush: true);
    return outputPath;
  }

  /// In-memory robot / alien ring-modulation effect on 16-bit PCM WAV.
  static Uint8List applyRobotEffect(Uint8List bytes) {
    if (bytes.length < 44) return bytes;
    final info = _findWavData(bytes);
    if (info == null) return bytes;

    final result = Uint8List.fromList(bytes);
    final byteData = ByteData.sublistView(result);
    final sampleRate = info.sampleRate;
    final dataOffset = info.dataOffset;
    final sampleCount = info.dataSize ~/ 2; // 16-bit mono

    const carrierFreq = 50.0; // 50 Hz ring modulation

    for (int i = 0; i < sampleCount; i++) {
      final pos = dataOffset + i * 2;
      final sample = byteData.getInt16(pos, Endian.little);
      final t = i / sampleRate;
      final mod = math.sin(2 * math.pi * carrierFreq * t);
      final modulated = (sample * (0.35 + 0.65 * mod)).round().clamp(-32768, 32767);
      byteData.setInt16(pos, modulated, Endian.little);
    }

    return result;
  }

  /// In-memory multi-tap echo / delay effect on 16-bit PCM WAV.
  static Uint8List applyEchoEffect(Uint8List bytes) {
    if (bytes.length < 44) return bytes;
    final info = _findWavData(bytes);
    if (info == null) return bytes;

    final inputData = ByteData.sublistView(bytes);
    final result = Uint8List.fromList(bytes);
    final outputData = ByteData.sublistView(result);

    final sampleRate = info.sampleRate;
    final dataOffset = info.dataOffset;
    final sampleCount = info.dataSize ~/ 2;

    final delay1 = (sampleRate * 0.14).round(); // 140ms
    final delay2 = (sampleRate * 0.28).round(); // 280ms

    for (int i = 0; i < sampleCount; i++) {
      final pos = dataOffset + i * 2;
      final sample = inputData.getInt16(pos, Endian.little);

      double echo = sample.toDouble();
      if (i >= delay1) {
        final pos1 = dataOffset + (i - delay1) * 2;
        echo += inputData.getInt16(pos1, Endian.little) * 0.40;
      }
      if (i >= delay2) {
        final pos2 = dataOffset + (i - delay2) * 2;
        echo += inputData.getInt16(pos2, Endian.little) * 0.20;
      }

      final clamped = echo.round().clamp(-32768, 32767);
      outputData.setInt16(pos, clamped, Endian.little);
    }

    return result;
  }

  static _WavInfo? _findWavData(Uint8List bytes) {
    if (bytes.length < 44) return null;
    final byteData = ByteData.sublistView(bytes);

    final riff = String.fromCharCodes(bytes.sublist(0, 4));
    final wave = String.fromCharCodes(bytes.sublist(8, 12));
    if (riff != 'RIFF' || wave != 'WAVE') return null;

    int offset = 12;
    int sampleRate = 44100;
    int dataOffset = -1;
    int dataSize = -1;

    while (offset + 8 <= bytes.length) {
      final chunkId = String.fromCharCodes(bytes.sublist(offset, offset + 4));
      final chunkSize = byteData.getUint32(offset + 4, Endian.little);
      final chunkDataOffset = offset + 8;

      if (chunkId == 'fmt ') {
        if (chunkSize >= 8) {
          sampleRate = byteData.getUint32(chunkDataOffset + 4, Endian.little);
        }
      } else if (chunkId == 'data') {
        dataOffset = chunkDataOffset;
        dataSize = chunkSize;
        if (dataOffset + dataSize > bytes.length) {
          dataSize = bytes.length - dataOffset;
        }
        break;
      }

      offset = chunkDataOffset + chunkSize;
      if (chunkSize % 2 != 0) offset++;
    }

    if (dataOffset == -1 || dataSize <= 0) {
      dataOffset = 44;
      dataSize = bytes.length - 44;
      sampleRate = 44100;
    }

    return _WavInfo(dataOffset: dataOffset, dataSize: dataSize, sampleRate: sampleRate);
  }
}

class _WavInfo {
  final int dataOffset;
  final int dataSize;
  final int sampleRate;

  const _WavInfo({
    required this.dataOffset,
    required this.dataSize,
    required this.sampleRate,
  });
}
