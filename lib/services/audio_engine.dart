import 'scoring_service.dart';

/// Short sounds that mark recording start/stop and the score reveal.
enum Cue { start, stop, success }

/// Everything the game screen needs from the device.
/// The real implementation is AudioManager; tests use a fake.
abstract class AudioEngine {
  Future<bool> hasPermission();
  Future<void> startRecording(String key);
  Future<String?> stopRecording();
  Future<String> reverse(String path, String key);
  Future<void> play(String path, {double speed = 1.0});
  Future<void> setSpeed(double speed);
  Future<void> stop();
  Stream<void> get onPlaybackFinished;
  Future<ScoreResult> score(String originalPath, String reconstructedPath);

  /// Plays a cue and completes when it has finished, so a start cue
  /// never ends up inside the recording. Must never throw.
  Future<void> cue(Cue cue);
}
