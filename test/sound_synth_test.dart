import 'package:flutter_test/flutter_test.dart';
import 'package:reverse_talk/services/sound_synth.dart';

void main() {
  test('generates valid WAV sound effects', () {
    final beep = SoundSynth.generateBeep();
    expect(beep.length, greaterThan(44));
    expect(String.fromCharCodes(beep.sublist(0, 4)), 'RIFF');
    expect(String.fromCharCodes(beep.sublist(8, 12)), 'WAVE');

    final whoosh = SoundSynth.generateReverseWhoosh();
    expect(whoosh.length, greaterThan(44));
    expect(String.fromCharCodes(whoosh.sublist(0, 4)), 'RIFF');

    final chime = SoundSynth.generateSuccessChime();
    expect(chime.length, greaterThan(44));
    expect(String.fromCharCodes(chime.sublist(0, 4)), 'RIFF');
  });
}
