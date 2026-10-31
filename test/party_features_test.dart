import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:reverse_talk/services/audio_effects_service.dart';
import 'package:reverse_talk/services/prompt_service.dart';
import 'package:reverse_talk/services/sound_synth.dart';
import 'package:reverse_talk/services/storage_service.dart';

void main() {
  group('PromptService', () {
    test('contains rich bank of Egyptian & Arabic prompts', () {
      expect(PromptService.prompts.length, greaterThanOrEqualTo(15));
      for (final p in PromptService.prompts) {
        expect(p.text.isNotEmpty, isTrue);
        expect(p.category.isNotEmpty, isTrue);
        expect(p.tip.isNotEmpty, isTrue);
      }
    });

    test('getRandomPrompt returns valid prompt and excludes previous', () {
      final p1 = PromptService.getRandomPrompt();
      expect(p1.text.isNotEmpty, isTrue);

      final p2 = PromptService.getRandomPrompt(p1.text);
      expect(p2.text, isNot(equals(p1.text)));
    });
  });

  group('AudioEffectsService', () {
    late Uint8List sampleWavBytes;

    setUp(() {
      // Generate a short 0.2s 44100Hz beep WAV
      sampleWavBytes = SoundSynth.generateBeep();
    });

    test('applies robot effect without corrupting WAV header', () {
      final robotBytes = AudioEffectsService.applyRobotEffect(sampleWavBytes);
      expect(robotBytes.length, equals(sampleWavBytes.length));
      final riff = String.fromCharCodes(robotBytes.sublist(0, 4));
      final wave = String.fromCharCodes(robotBytes.sublist(8, 12));
      expect(riff, equals('RIFF'));
      expect(wave, equals('WAVE'));
    });

    test('applies echo effect without corrupting WAV header', () {
      final echoBytes = AudioEffectsService.applyEchoEffect(sampleWavBytes);
      expect(echoBytes.length, equals(sampleWavBytes.length));
      final riff = String.fromCharCodes(echoBytes.sublist(0, 4));
      final wave = String.fromCharCodes(echoBytes.sublist(8, 12));
      expect(riff, equals('RIFF'));
      expect(wave, equals('WAVE'));
    });

    test('handles short/invalid buffers safely without crashing', () {
      final empty = Uint8List(10);
      expect(AudioEffectsService.applyRobotEffect(empty), equals(empty));
      expect(AudioEffectsService.applyEchoEffect(empty), equals(empty));
    });
  });

  group('SavedChallenge with Multiplayer attempts', () {
    test('serializes and deserializes multiple player attempts correctly', () {
      const challenge = SavedChallenge(
        id: '12345',
        title: 'تحدي الأرانب',
        date: '30/10/2026',
        originalPath: '/path/orig.wav',
        reversedPath: '/path/rev.wav',
        reconstructedPath: '/path/recon.wav',
        score: 92,
        aiText: '',
        attempts: [
          PlayerAttempt(
            playerName: 'أحمد',
            imitationPath: '/path/imit1.wav',
            reconstructedPath: '/path/recon1.wav',
            score: 75,
          ),
          PlayerAttempt(
            playerName: 'سارة',
            imitationPath: '/path/imit2.wav',
            reconstructedPath: '/path/recon2.wav',
            score: 92,
          ),
        ],
      );

      final jsonMap = challenge.toJson();
      final loaded = SavedChallenge.fromJson(jsonMap);

      expect(loaded.id, equals('12345'));
      expect(loaded.score, equals(92));
      expect(loaded.attempts.length, equals(2));
      expect(loaded.attempts[0].playerName, equals('أحمد'));
      expect(loaded.attempts[0].score, equals(75));
      expect(loaded.attempts[1].playerName, equals('سارة'));
      expect(loaded.attempts[1].score, equals(92));
    });

    test('is backward compatible when attempts field is missing', () {
      final legacyJson = {
        'id': '999',
        'title': 'تحدي قديم',
        'date': '29/10/2026',
        'originalPath': '/path/orig.wav',
        'reversedPath': '/path/rev.wav',
        'reconstructedPath': '/path/recon.wav',
        'score': 84,
        'aiText': '',
      };

      final loaded = SavedChallenge.fromJson(legacyJson);
      expect(loaded.id, equals('999'));
      expect(loaded.attempts.length, equals(1));
      expect(loaded.attempts.first.playerName, equals('اللاعب 2'));
      expect(loaded.attempts.first.score, equals(84));
    });
  });
}
