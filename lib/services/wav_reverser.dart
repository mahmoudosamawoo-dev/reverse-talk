import 'dart:io';
import 'dart:typed_data';

class WavReverser {
  /// Reverses the audio data inside a WAV (PCM) file and writes to [outputPath].
  static Future<String> reverseWav(String inputPath, String outputPath) async {
    final inputFile = File(inputPath);
    if (!await inputFile.exists()) {
      throw Exception('Input file does not exist: $inputPath');
    }

    final bytes = await inputFile.readAsBytes();
    final reversedBytes = reverseWavBytes(bytes);

    final outputFile = File(outputPath);
    await outputFile.writeAsBytes(reversedBytes, flush: true);
    return outputPath;
  }

  /// In-memory WAV reversal logic.
  static Uint8List reverseWavBytes(Uint8List bytes) {
    if (bytes.length < 44) {
      throw Exception('Invalid WAV file: size is less than 44 bytes.');
    }

    final byteData = ByteData.sublistView(bytes);

    // Verify "RIFF" header
    final riff = String.fromCharCodes(bytes.sublist(0, 4));
    final wave = String.fromCharCodes(bytes.sublist(8, 12));
    if (riff != 'RIFF' || wave != 'WAVE') {
      throw Exception('Not a valid RIFF/WAVE file.');
    }

    int offset = 12;
    int blockAlign = 2; // Default 16-bit mono (2 bytes per sample frame)
    int dataOffset = -1;
    int dataSize = -1;

    // Parse chunks
    while (offset + 8 <= bytes.length) {
      final chunkId = String.fromCharCodes(bytes.sublist(offset, offset + 4));
      final chunkSize = byteData.getUint32(offset + 4, Endian.little);
      final chunkDataOffset = offset + 8;

      if (chunkId == 'fmt ') {
        if (chunkSize >= 14) {
          final channels = byteData.getUint16(chunkDataOffset + 2, Endian.little);
          final bitsPerSample = chunkSize >= 16 
              ? byteData.getUint16(chunkDataOffset + 14, Endian.little)
              : 16;
          blockAlign = byteData.getUint16(chunkDataOffset + 12, Endian.little);
          if (blockAlign <= 0) {
            blockAlign = (channels * (bitsPerSample ~/ 8)).clamp(1, 8);
          }
        }
      } else if (chunkId == 'data') {
        dataOffset = chunkDataOffset;
        dataSize = chunkSize;
        // Don't break immediately in case chunk size is truncated or clamped
        if (dataOffset + dataSize > bytes.length) {
          dataSize = bytes.length - dataOffset;
        }
        break;
      }

      offset = chunkDataOffset + chunkSize;
      // Word alignment (chunks must be padded to even byte boundary)
      if (chunkSize % 2 != 0) {
        offset++;
      }
    }

    if (dataOffset == -1 || dataSize <= 0) {
      // Fallback: Assume standard 44-byte header
      dataOffset = 44;
      dataSize = bytes.length - 44;
      blockAlign = 2;
    }

    // Clone array
    final result = Uint8List.fromList(bytes);

    // Calculate number of frames
    final frameCount = dataSize ~/ blockAlign;

    // Reverse sample frames in-place inside result
    for (int i = 0; i < frameCount ~/ 2; i++) {
      final startA = dataOffset + i * blockAlign;
      final startB = dataOffset + (frameCount - 1 - i) * blockAlign;

      for (int b = 0; b < blockAlign; b++) {
        final temp = result[startA + b];
        result[startA + b] = result[startB + b];
        result[startB + b] = temp;
      }
    }

    return result;
  }
}
