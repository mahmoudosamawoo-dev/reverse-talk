import 'dart:async';
import 'dart:io';
import 'package:audioplayers/audioplayers.dart';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';
import 'wav_reverser.dart';
import 'sound_synth.dart';

class AudioManager {
  static final AudioManager _instance = AudioManager._internal();
  factory AudioManager() => _instance;
  AudioManager._internal();

  final AudioRecorder _recorder = AudioRecorder();
  final AudioPlayer _player = AudioPlayer();
  final AudioPlayer _sfxPlayer = AudioPlayer();

  bool _isRecording = false;
  bool get isRecording => _isRecording;

  AudioPlayer get player => _player;

  String? _beepPath;
  String? _whooshPath;
  String? _chimePath;
  String? _tickPath;
  String? _explosionPath;

  /// Check and request microphone permission
  Future<bool> hasPermission() async {
    return await _recorder.hasPermission();
  }

  /// Start recording to a WAV file with the given [nameKey]
  Future<String> startRecording(String nameKey) async {
    final tempDir = await getTemporaryDirectory();
    final timestamp = DateTime.now().millisecondsSinceEpoch;
    final filePath = '${tempDir.path}/${nameKey}_$timestamp.wav';

    // Play tactile beep
    await playBeep();

    await _recorder.start(
      const RecordConfig(
        encoder: AudioEncoder.wav,
        sampleRate: 44100,
        numChannels: 1,
        bitRate: 128000,
      ),
      path: filePath,
    );

    _isRecording = true;
    return filePath;
  }

  /// Stop current recording and return the recorded file path
  Future<String?> stopRecording() async {
    if (!_isRecording) return null;
    final path = await _recorder.stop();
    _isRecording = false;
    return path;
  }

  /// Reverses the given WAV audio and returns the new reversed file path
  Future<String> reverseAudio(String inputPath, String outputNameKey) async {
    final tempDir = await getTemporaryDirectory();
    final timestamp = DateTime.now().millisecondsSinceEpoch;
    final outputPath = '${tempDir.path}/${outputNameKey}_rev_$timestamp.wav';

    await WavReverser.reverseWav(inputPath, outputPath);
    // Play reverse sci-fi sound effect
    await playWhoosh();

    return outputPath;
  }

  /// Plays audio from a local file path with custom playback speed
  Future<void> playFile(String path, {double speed = 1.0}) async {
    await _player.stop();
    await _player.setPlaybackRate(speed);
    await _player.play(DeviceFileSource(path));
  }

  /// Set speed on the active player
  Future<void> setSpeed(double speed) async {
    await _player.setPlaybackRate(speed);
  }

  /// Pause current playback
  Future<void> pause() async {
    await _player.pause();
  }

  /// Resume current playback
  Future<void> resume() async {
    await _player.resume();
  }

  /// Stop current playback
  Future<void> stop() async {
    await _player.stop();
  }

  /// Seek to duration
  Future<void> seek(Duration position) async {
    await _player.seek(position);
  }

  // --- Sound Effects with explicit .wav paths for iOS AVPlayer ---

  Future<void> playBeep() async {
    try {
      if (_beepPath == null) {
        final tempDir = await getTemporaryDirectory();
        final file = File('${tempDir.path}/sfx_beep.wav');
        if (!await file.exists()) {
          await file.writeAsBytes(SoundSynth.generateBeep());
        }
        _beepPath = file.path;
      }
      await _sfxPlayer.stop();
      await _sfxPlayer.play(DeviceFileSource(_beepPath!));
    } catch (_) {}
  }

  Future<void> playWhoosh() async {
    try {
      if (_whooshPath == null) {
        final tempDir = await getTemporaryDirectory();
        final file = File('${tempDir.path}/sfx_whoosh.wav');
        if (!await file.exists()) {
          await file.writeAsBytes(SoundSynth.generateReverseWhoosh());
        }
        _whooshPath = file.path;
      }
      await _sfxPlayer.stop();
      await _sfxPlayer.play(DeviceFileSource(_whooshPath!));
    } catch (_) {}
  }

  Future<void> playChime() async {
    try {
      if (_chimePath == null) {
        final tempDir = await getTemporaryDirectory();
        final file = File('${tempDir.path}/sfx_chime.wav');
        if (!await file.exists()) {
          await file.writeAsBytes(SoundSynth.generateSuccessChime());
        }
        _chimePath = file.path;
      }
      await _sfxPlayer.stop();
      await _sfxPlayer.play(DeviceFileSource(_chimePath!));
    } catch (_) {}
  }

  Future<void> playTick() async {
    try {
      if (_tickPath == null) {
        final tempDir = await getTemporaryDirectory();
        final file = File('${tempDir.path}/sfx_tick.wav');
        if (!await file.exists()) {
          await file.writeAsBytes(SoundSynth.generateTick());
        }
        _tickPath = file.path;
      }
      await _sfxPlayer.stop();
      await _sfxPlayer.play(DeviceFileSource(_tickPath!));
    } catch (_) {}
  }

  Future<void> playExplosion() async {
    try {
      if (_explosionPath == null) {
        final tempDir = await getTemporaryDirectory();
        final file = File('${tempDir.path}/sfx_explosion.wav');
        if (!await file.exists()) {
          await file.writeAsBytes(SoundSynth.generateExplosion());
        }
        _explosionPath = file.path;
      }
      await _sfxPlayer.stop();
      await _sfxPlayer.play(DeviceFileSource(_explosionPath!));
    } catch (_) {}
  }

  Stream<Amplitude> get onAmplitudeChanged =>
      _recorder.onAmplitudeChanged(const Duration(milliseconds: 80));

  Stream<PlayerState> get onPlayerStateChanged => _player.onPlayerStateChanged;
  Stream<Duration> get onPositionChanged => _player.onPositionChanged;
  Stream<Duration> get onDurationChanged => _player.onDurationChanged;

  void dispose() {
    _recorder.dispose();
    _player.dispose();
    _sfxPlayer.dispose();
  }
}
