import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:reverse_talk/services/wav_reverser.dart';

void main() {
  test('reverses 16-bit mono WAV frames correctly', () {
    // Construct a minimal 44-byte WAV with 4 samples: 10, 20, 30, 40
    final byteData = ByteData(44 + 8);
    // RIFF
    byteData.setUint8(0, 0x52); // 'R'
    byteData.setUint8(1, 0x49); // 'I'
    byteData.setUint8(2, 0x46); // 'F'
    byteData.setUint8(3, 0x46); // 'F'
    byteData.setUint32(4, 44 + 8 - 8, Endian.little);
    // WAVE
    byteData.setUint8(8, 0x57);  // 'W'
    byteData.setUint8(9, 0x41);  // 'A'
    byteData.setUint8(10, 0x56); // 'V'
    byteData.setUint8(11, 0x45); // 'E'
    // fmt
    byteData.setUint8(12, 0x66); // 'f'
    byteData.setUint8(13, 0x6D); // 'm'
    byteData.setUint8(14, 0x74); // 't'
    byteData.setUint8(15, 0x20); // ' '
    byteData.setUint32(16, 16, Endian.little); // chunk size 16
    byteData.setUint16(20, 1, Endian.little); // PCM
    byteData.setUint16(22, 1, Endian.little); // 1 channel
    byteData.setUint32(24, 44100, Endian.little); // sample rate
    byteData.setUint32(28, 44100 * 2, Endian.little); // byte rate
    byteData.setUint16(32, 2, Endian.little); // block align = 2
    byteData.setUint16(34, 16, Endian.little); // bits per sample = 16
    // data
    byteData.setUint8(36, 0x64); // 'd'
    byteData.setUint8(37, 0x61); // 'a'
    byteData.setUint8(38, 0x74); // 't'
    byteData.setUint8(39, 0x61); // 'a'
    byteData.setUint32(40, 8, Endian.little); // 8 bytes = 4 samples

    // Samples: 10, 20, 30, 40
    byteData.setInt16(44, 10, Endian.little);
    byteData.setInt16(46, 20, Endian.little);
    byteData.setInt16(48, 30, Endian.little);
    byteData.setInt16(50, 40, Endian.little);

    final inputBytes = byteData.buffer.asUint8List();
    final reversedBytes = WavReverser.reverseWavBytes(inputBytes);

    final reversedView = ByteData.sublistView(reversedBytes);
    expect(reversedView.getInt16(44, Endian.little), 40);
    expect(reversedView.getInt16(46, Endian.little), 30);
    expect(reversedView.getInt16(48, Endian.little), 20);
    expect(reversedView.getInt16(50, Endian.little), 10);
  });

  test('reverses 16-bit stereo WAV frames without swapping L/R channels', () {
    // 2 samples stereo: (L1=100, R1=200), (L2=300, R2=400)
    // After reverse: (L2=300, R2=400), (L1=100, R1=200)
    final byteData = ByteData(44 + 8);
    // RIFF
    byteData.setUint8(0, 0x52);
    byteData.setUint8(1, 0x49);
    byteData.setUint8(2, 0x46);
    byteData.setUint8(3, 0x46);
    byteData.setUint32(4, 44 + 8 - 8, Endian.little);
    // WAVE
    byteData.setUint8(8, 0x57);
    byteData.setUint8(9, 0x41);
    byteData.setUint8(10, 0x56);
    byteData.setUint8(11, 0x45);
    // fmt
    byteData.setUint8(12, 0x66);
    byteData.setUint8(13, 0x6D);
    byteData.setUint8(14, 0x74);
    byteData.setUint8(15, 0x20);
    byteData.setUint32(16, 16, Endian.little);
    byteData.setUint16(20, 1, Endian.little); // PCM
    byteData.setUint16(22, 2, Endian.little); // 2 channels (Stereo)
    byteData.setUint32(24, 44100, Endian.little);
    byteData.setUint32(28, 44100 * 4, Endian.little);
    byteData.setUint16(32, 4, Endian.little); // block align = 4
    byteData.setUint16(34, 16, Endian.little); // bits per sample = 16
    // data
    byteData.setUint8(36, 0x64);
    byteData.setUint8(37, 0x61);
    byteData.setUint8(38, 0x74);
    byteData.setUint8(39, 0x61);
    byteData.setUint32(40, 8, Endian.little);

    // Frame 1: L1=100, R1=200
    byteData.setInt16(44, 100, Endian.little);
    byteData.setInt16(46, 200, Endian.little);
    // Frame 2: L2=300, R2=400
    byteData.setInt16(48, 300, Endian.little);
    byteData.setInt16(50, 400, Endian.little);

    final inputBytes = byteData.buffer.asUint8List();
    final reversedBytes = WavReverser.reverseWavBytes(inputBytes);

    final reversedView = ByteData.sublistView(reversedBytes);
    // Frame 1 should now be L2, R2
    expect(reversedView.getInt16(44, Endian.little), 300);
    expect(reversedView.getInt16(46, Endian.little), 400);
    // Frame 2 should now be L1, R1
    expect(reversedView.getInt16(48, Endian.little), 100);
    expect(reversedView.getInt16(50, Endian.little), 200);
  });
}
