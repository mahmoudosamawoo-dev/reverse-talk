import 'dart:async';
import 'dart:io';
import 'package:audioplayers/audioplayers.dart';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';
import 'audio_engine.dart';
import 'scoring_service.dart';
import 'tone_synth.dart';
import 'wav_reverser.dart';

/// Device implementation of [AudioEngine]: mic via `record`, playback via
/// `audioplayers`, reversing, scoring and cue synthesis in pure Dart.
class AudioManager implements AudioEngine {
  static final AudioManager _instance = AudioManager._internal();
  factory AudioManager() => _instance;
  AudioManager._internal();

  final AudioRecorder _recorder = AudioRecorder();
  final AudioPlayer _player = AudioPlayer();
  final AudioPlayer _fx = AudioPlayer();
  final Map<Cue, String> _cuePaths = {};
  bool _isRecording = false;
  bool _contextSet = false;

  Future<String> _tempPath(String key) async {
    final dir = await getTemporaryDirectory();
    return '${dir.path}/${key}_${DateTime.now().millisecondsSinceEpoch}.wav';
  }

  /// After recording, iOS leaves the session in play-and-record, which routes
  /// output to the quiet earpiece. Force the loudspeaker for a party game.
  Future<void> _ensureSpeaker() async {
    if (_contextSet) return;
    final ctx =
        AudioContextConfig(route: AudioContextConfigRoute.speaker).build();
    await _player.setAudioContext(ctx);
    await _fx.setAudioContext(ctx);
    _contextSet = true;
  }

  Future<String> _writeCue(Cue cue) async {
    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/cue_${cue.name}.wav');
    await file.writeAsBytes(ToneSynth.render(cue), flush: true);
    return file.path;
  }

  @override
  Future<void> cue(Cue cue) async {
    try {
      await _ensureSpeaker();
      final path = _cuePaths[cue] ??= await _writeCue(cue);
      await _fx.stop();
      await _fx.play(DeviceFileSource(path));
      await Future<void>.delayed(
          ToneSynth.duration(cue) + const Duration(milliseconds: 40));
    } catch (_) {
      // Cues are feedback only; a failed beep must never block the game.
    }
  }

  @override
  Future<bool> hasPermission() => _recorder.hasPermission();

  @override
  Future<void> startRecording(String key) async {
    await _recorder.start(
      const RecordConfig(
        encoder: AudioEncoder.wav,
        sampleRate: 44100,
        numChannels: 1,
      ),
      path: await _tempPath(key),
    );
    _isRecording = true;
  }

  @override
  Future<String?> stopRecording() async {
    if (!_isRecording) return null;
    _isRecording = false;
    return _recorder.stop();
  }

  @override
  Future<String> reverse(String path, String key) async =>
      WavReverser.reverseWav(path, await _tempPath(key));

  @override
  Future<void> play(String path, {double speed = 1.0}) async {
    await _ensureSpeaker();
    await _player.stop();
    await _player.setPlaybackRate(speed);
    await _player.play(DeviceFileSource(path));
  }

  @override
  Future<void> setSpeed(double speed) => _player.setPlaybackRate(speed);

  @override
  Future<void> stop() => _player.stop();

  @override
  Stream<void> get onPlaybackFinished => _player.onPlayerComplete;

  @override
  Future<ScoreResult> score(String originalPath, String reconstructedPath) =>
      ScoringService.calculateScore(
        originalPath: originalPath,
        reconstructedPath: reconstructedPath,
      );
}
