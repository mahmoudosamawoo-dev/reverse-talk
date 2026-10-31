import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:audioplayers/audioplayers.dart';
import '../services/audio_manager.dart';
import '../services/scoring_service.dart';
import '../theme/app_theme.dart';

class PureGameScreen extends StatefulWidget {
  const PureGameScreen({super.key});

  @override
  State<PureGameScreen> createState() => _PureGameScreenState();
}

class _PureGameScreenState extends State<PureGameScreen> {
  final AudioManager _audio = AudioManager();

  // 0: Initial recording
  // 1: Listen to reversed & Record imitation
  // 2: Results & Comparison
  int _phase = 0;

  // File paths
  String? _originalAudioPath;
  String? _reversedAudioPath;
  String? _imitationAudioPath;
  String? _reconstructedAudioPath;

  // Recording state
  bool _isRecording = false;
  int _recordSeconds = 0;
  Timer? _recordTimer;

  // Playback state
  String? _activeAudioPath;
  double _playbackSpeed = 1.0;
  StreamSubscription<PlayerState>? _playerSub;

  // Result
  ScoreResult? _score;
  bool _isProcessing = false;

  @override
  void initState() {
    super.initState();
    _playerSub = _audio.onPlayerStateChanged.listen((state) {
      if (state == PlayerState.completed || state == PlayerState.stopped) {
        if (mounted) setState(() => _activeAudioPath = null);
      }
    });
  }

  @override
  void dispose() {
    _recordTimer?.cancel();
    _playerSub?.cancel();
    _audio.stop();
    super.dispose();
  }

  void _reset() {
    HapticFeedback.lightImpact();
    _audio.stop();
    _recordTimer?.cancel();
    setState(() {
      _phase = 0;
      _originalAudioPath = null;
      _reversedAudioPath = null;
      _imitationAudioPath = null;
      _reconstructedAudioPath = null;
      _score = null;
      _isRecording = false;
      _isProcessing = false;
      _activeAudioPath = null;
      _playbackSpeed = 1.0;
    });
  }

  // --- AUDIO LOGIC ---

  Future<void> _startOriginalRecording() async {
    final hasPerm = await _audio.hasPermission();
    if (!hasPerm) return;

    await _audio.stop();
    HapticFeedback.selectionClick();

    try {
      await _audio.startRecording('orig');
      setState(() {
        _isRecording = true;
        _recordSeconds = 0;
      });

      _recordTimer?.cancel();
      _recordTimer = Timer.periodic(const Duration(seconds: 1), (t) {
        if (mounted) setState(() => _recordSeconds++);
      });
    } catch (_) {
      setState(() => _isRecording = false);
    }
  }

  Future<void> _stopOriginalRecording() async {
    _recordTimer?.cancel();
    HapticFeedback.selectionClick();

    setState(() {
      _isRecording = false;
      _isProcessing = true;
    });

    try {
      final path = await _audio.stopRecording();
      if (path == null) {
        setState(() => _isProcessing = false);
        return;
      }

      _originalAudioPath = path;
      final rev = await _audio.reverseAudio(path, 'rev');
      _reversedAudioPath = rev;

      if (mounted) {
        setState(() {
          _isProcessing = false;
          _phase = 1;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _isProcessing = false);
    }
  }

  Future<void> _togglePlayReversed() async {
    if (_reversedAudioPath == null) return;
    HapticFeedback.selectionClick();

    if (_activeAudioPath == _reversedAudioPath) {
      await _audio.stop();
      setState(() => _activeAudioPath = null);
    } else {
      setState(() => _activeAudioPath = _reversedAudioPath);
      await _audio.playFile(_reversedAudioPath!, speed: _playbackSpeed);
    }
  }

  Future<void> _toggleSpeed() async {
    HapticFeedback.selectionClick();
    final nextSpeed = _playbackSpeed == 1.0 ? 0.7 : 1.0;
    setState(() => _playbackSpeed = nextSpeed);
    if (_activeAudioPath != null) {
      await _audio.setSpeed(nextSpeed);
    }
  }

  Future<void> _startImitationRecording() async {
    await _audio.stop();
    setState(() => _activeAudioPath = null);

    final hasPerm = await _audio.hasPermission();
    if (!hasPerm) return;

    HapticFeedback.selectionClick();

    try {
      await _audio.startRecording('imit');
      setState(() {
        _isRecording = true;
        _recordSeconds = 0;
      });

      _recordTimer?.cancel();
      _recordTimer = Timer.periodic(const Duration(seconds: 1), (t) {
        if (mounted) setState(() => _recordSeconds++);
      });
    } catch (_) {
      setState(() => _isRecording = false);
    }
  }

  Future<void> _stopImitationRecording() async {
    _recordTimer?.cancel();
    HapticFeedback.selectionClick();

    setState(() {
      _isRecording = false;
      _isProcessing = true;
    });

    try {
      final path = await _audio.stopRecording();
      if (path == null || _originalAudioPath == null) {
        setState(() => _isProcessing = false);
        return;
      }

      _imitationAudioPath = path;
      final recon = await _audio.reverseAudio(path, 'recon');
      _reconstructedAudioPath = recon;

      final res = await ScoringService.calculateScore(
        originalPath: _originalAudioPath!,
        reconstructedPath: recon,
      );

      if (mounted) {
        setState(() {
          _score = res;
          _isProcessing = false;
          _phase = 2;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _isProcessing = false);
    }
  }

  Future<void> _togglePlayOriginal() async {
    if (_originalAudioPath == null) return;
    HapticFeedback.selectionClick();

    if (_activeAudioPath == _originalAudioPath) {
      await _audio.stop();
      setState(() => _activeAudioPath = null);
    } else {
      setState(() => _activeAudioPath = _originalAudioPath);
      await _audio.playFile(_originalAudioPath!);
    }
  }

  Future<void> _togglePlayReconstructed() async {
    if (_reconstructedAudioPath == null) return;
    HapticFeedback.selectionClick();

    if (_activeAudioPath == _reconstructedAudioPath) {
      await _audio.stop();
      setState(() => _activeAudioPath = null);
    } else {
      setState(() => _activeAudioPath = _reconstructedAudioPath);
      await _audio.playFile(_reconstructedAudioPath!);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bgLight,
      body: SafeArea(
        child: Column(
          children: [
            _buildHeader(),
            Expanded(
              child: _isProcessing
                  ? _buildProcessing()
                  : AnimatedSwitcher(
                      duration: const Duration(milliseconds: 200),
                      child: _buildPhaseView(),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  // --- HEADER: UNDERSTATED & QUIET ---
  Widget _buildHeader() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
      decoration: const BoxDecoration(
        color: AppColors.bgLight,
        border: Border(bottom: BorderSide(color: AppColors.border, width: 0.8)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          const Text(
            'بالعكس',
            style: TextStyle(
              color: AppColors.textPrimary,
              fontSize: 18,
              fontWeight: FontWeight.w600,
              letterSpacing: -0.3,
            ),
          ),
          if (_phase > 0)
            GestureDetector(
              onTap: _reset,
              behavior: HitTestBehavior.opaque,
              child: const Padding(
                padding: EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                child: Text(
                  'إعادة',
                  style: TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildProcessing() {
    return const Center(
      child: SizedBox(
        width: 24,
        height: 24,
        child: CircularProgressIndicator(
          strokeWidth: 2,
          color: AppColors.textPrimary,
        ),
      ),
    );
  }

  Widget _buildPhaseView() {
    switch (_phase) {
      case 0:
        return _buildPhase0();
      case 1:
        return _buildPhase1();
      case 2:
      default:
        return _buildPhase2();
    }
  }

  // ========================================================
  // PHASE 0: التسجيل الأول (Initial Recording)
  // ========================================================
  Widget _buildPhase0() {
    final timerText = '00:${_recordSeconds.toString().padLeft(2, '0')}';

    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 28),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              _isRecording ? timerText : 'تسجيل الصوت',
              style: TextStyle(
                color: _isRecording ? AppColors.recordRed : AppColors.textPrimary,
                fontSize: 22,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 48),

            // Minimalist Circular Record Affordance (Apple Voice Memos Style)
            GestureDetector(
              onTap: _isRecording ? _stopOriginalRecording : _startOriginalRecording,
              behavior: HitTestBehavior.opaque,
              child: Container(
                width: 84,
                height: 84,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white,
                  border: Border.all(
                    color: _isRecording ? AppColors.recordRed : AppColors.border,
                    width: 1.5,
                  ),
                ),
                child: Center(
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 150),
                    width: _isRecording ? 24 : 56,
                    height: _isRecording ? 24 : 56,
                    decoration: BoxDecoration(
                      color: AppColors.recordRed,
                      borderRadius: BorderRadius.circular(_isRecording ? 6 : 28),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 28),

            Text(
              _isRecording ? 'إيقاف' : 'اضغط للتسجيل',
              style: const TextStyle(
                color: AppColors.textSecondary,
                fontSize: 13,
                fontWeight: FontWeight.w400,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ========================================================
  // PHASE 1: الاستماع والتسجيل الثاني (Listen & Imitate)
  // ========================================================
  Widget _buildPhase1() {
    final isPlayingReversed = _activeAudioPath == _reversedAudioPath;
    final timerText = '00:${_recordSeconds.toString().padLeft(2, '0')}';

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 36),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Row 1: Reversed Playback Card
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.border, width: 0.8),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    GestureDetector(
                      onTap: _togglePlayReversed,
                      behavior: HitTestBehavior.opaque,
                      child: Container(
                        width: 44,
                        height: 44,
                        decoration: const BoxDecoration(
                          color: AppColors.primary,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          isPlayingReversed ? Icons.pause_rounded : Icons.play_arrow_rounded,
                          color: Colors.white,
                          size: 24,
                        ),
                      ),
                    ),
                    const SizedBox(width: 14),
                    const Text(
                      'الصوت المعكوس',
                      style: TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 15,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
                GestureDetector(
                  onTap: _toggleSpeed,
                  behavior: HitTestBehavior.opaque,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                      color: AppColors.bgLight,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: AppColors.border, width: 0.8),
                    ),
                    child: Text(
                      '${_playbackSpeed}x',
                      style: const TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const Spacer(),

          // Center: Player 2 Record Affordance
          Center(
            child: Column(
              children: [
                Text(
                  _isRecording ? timerText : 'تسجيل التقليد',
                  style: TextStyle(
                    color: _isRecording ? AppColors.recordRed : AppColors.textPrimary,
                    fontSize: 20,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 32),
                GestureDetector(
                  onTap: _isRecording ? _stopImitationRecording : _startImitationRecording,
                  behavior: HitTestBehavior.opaque,
                  child: Container(
                    width: 84,
                    height: 84,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.white,
                      border: Border.all(
                        color: _isRecording ? AppColors.recordRed : AppColors.border,
                        width: 1.5,
                      ),
                    ),
                    child: Center(
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 150),
                        width: _isRecording ? 24 : 56,
                        height: _isRecording ? 24 : 56,
                        decoration: BoxDecoration(
                          color: AppColors.recordRed,
                          borderRadius: BorderRadius.circular(_isRecording ? 6 : 28),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                Text(
                  _isRecording ? 'إيقاف وكشف النتيجة' : 'اضغط وسجل تقليدك',
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 13,
                    fontWeight: FontWeight.w400,
                  ),
                ),
              ],
            ),
          ),
          const Spacer(),
        ],
      ),
    );
  }

  // ========================================================
  // PHASE 2: النتيجة والمقارنة (Result & Comparison)
  // ========================================================
  Widget _buildPhase2() {
    final score = _score;
    final isPlayingOrig = _activeAudioPath == _originalAudioPath;
    final isPlayingRecon = _activeAudioPath == _reconstructedAudioPath;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Spacer(),

          // Minimalist Large Percentage
          Center(
            child: Column(
              children: [
                Text(
                  '${score?.percentage ?? 80}%',
                  style: const TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 54,
                    fontWeight: FontWeight.w600,
                    letterSpacing: -1,
                  ),
                ),
                const SizedBox(height: 4),
                const Text(
                  'نسبة التطابق',
                  style: TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 14,
                    fontWeight: FontWeight.w400,
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 44),

          // Audio Row 1: Original Voice
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.border, width: 0.8),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'الصوت الأصلي',
                  style: TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                GestureDetector(
                  onTap: _togglePlayOriginal,
                  behavior: HitTestBehavior.opaque,
                  child: Container(
                    width: 36,
                    height: 36,
                    decoration: const BoxDecoration(
                      color: AppColors.primary,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      isPlayingOrig ? Icons.pause_rounded : Icons.play_arrow_rounded,
                      color: Colors.white,
                      size: 20,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),

          // Audio Row 2: Reconstructed from imitation
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.border, width: 0.8),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'التقليد بعد العكس',
                  style: TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                GestureDetector(
                  onTap: _togglePlayReconstructed,
                  behavior: HitTestBehavior.opaque,
                  child: Container(
                    width: 36,
                    height: 36,
                    decoration: const BoxDecoration(
                      color: AppColors.primary,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      isPlayingRecon ? Icons.pause_rounded : Icons.play_arrow_rounded,
                      color: Colors.white,
                      size: 20,
                    ),
                  ),
                ),
              ],
            ),
          ),

          const Spacer(),

          // Minimalist Black Pill Action Button
          GestureDetector(
            onTap: _reset,
            behavior: HitTestBehavior.opaque,
            child: Container(
              height: 50,
              decoration: BoxDecoration(
                color: AppColors.primary,
                borderRadius: BorderRadius.circular(25),
              ),
              child: const Center(
                child: Text(
                  'جولة جديدة',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 15,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
        ],
      ),
    );
  }
}
