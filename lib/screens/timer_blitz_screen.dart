import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:audioplayers/audioplayers.dart';
import '../services/audio_manager.dart';
import '../services/prompt_service.dart';
import '../services/scoring_service.dart';
import '../services/storage_service.dart';
import '../theme/app_theme.dart';
import '../widgets/minimalist_waveform.dart';
import '../widgets/mini_equalizer_icon.dart';
import '../widgets/ready_countdown_overlay.dart';

class TimerBlitzScreen extends StatefulWidget {
  final SavedChallenge? initialChallenge;

  const TimerBlitzScreen({
    super.key,
    this.initialChallenge,
  });

  @override
  State<TimerBlitzScreen> createState() => _TimerBlitzScreenState();
}

class _TimerBlitzScreenState extends State<TimerBlitzScreen> with TickerProviderStateMixin {
  final AudioManager _audio = AudioManager();

  // Steps:
  // 0: إعداد السرعة وتسجيل الجملة الخاطفة
  // 1: الاستماع الخاطف
  // 2: التسجيل ضد العداد والتكتكة
  // 3: سكور السرعة والنتيجة الخاطفة
  int _step = 0;

  // Blitz Duration Options
  int _blitzLimitSeconds = 7; // 5, 7, 10
  ChallengePrompt? _activePrompt;

  // File paths
  String? _originalAudioPath;
  String? _reversedAudioPath;
  String? _reconstructedAudioPath;

  // Step 0 recording
  bool _isStep0Recording = false;
  int _step0Seconds = 0;
  Timer? _step0Timer;

  // Step 1 playback
  bool _isPlaying = false;
  int _listenCountdown = 10;
  Timer? _listenTimer;

  // Step 2 Blitz Recording
  bool _isBlitzRecording = false;
  double _blitzElapsed = 0.0;
  Timer? _blitzTimer;
  bool _timeRanOut = false;

  // Step 3 Scoring
  ScoreResult? _score;
  int _speedBonus = 0;
  int _totalBlitzScore = 0;
  bool _isProcessing = false;
  bool _isSaved = false;

  String? _activeAudioPlaying;
  StreamSubscription<PlayerState>? _playerSub;

  late final AnimationController _clockPulseController;

  // 3-2-1 Countdown State
  bool _showCountdown = false;
  VoidCallback? _onCountdownDone;

  @override
  void initState() {
    super.initState();
    if (widget.initialChallenge != null) {
      final ch = widget.initialChallenge!;
      _step = 3;
      _originalAudioPath = ch.originalPath;
      _reversedAudioPath = ch.reversedPath;
      _reconstructedAudioPath = ch.reconstructedPath;
      _totalBlitzScore = ch.score;
      _speedBonus = 15;
      _score = ScoreResult(percentage: ch.score, title: 'ممتاز', comment: '', emoji: '', isWin: true);
      _activePrompt = ChallengePrompt(text: ch.aiText, category: 'تحدي محفوظ', tip: '');
      _isSaved = true;
    } else {
      _activePrompt = PromptService.getRandomPrompt();
    }

    _clockPulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );

    _playerSub = _audio.onPlayerStateChanged.listen((state) {
      if (state == PlayerState.completed || state == PlayerState.stopped) {
        if (mounted) {
          setState(() {
            _isPlaying = false;
            _activeAudioPlaying = null;
          });
        }
      }
    });
  }

  @override
  void dispose() {
    _step0Timer?.cancel();
    _listenTimer?.cancel();
    _blitzTimer?.cancel();
    _playerSub?.cancel();
    _clockPulseController.dispose();
    _audio.stop();
    super.dispose();
  }

  void _nextPrompt() {
    HapticFeedback.selectionClick();
    setState(() {
      _activePrompt = PromptService.getRandomPrompt(_activePrompt?.text);
    });
  }

  // --- STEP 0: RECORD TARGET PROMPT ---
  void _onStep0RecordPressed() {
    if (_isStep0Recording) {
      _stopStep0Recording();
    } else {
      HapticFeedback.selectionClick();
      setState(() {
        _showCountdown = true;
        _onCountdownDone = () {
          setState(() => _showCountdown = false);
          _startStep0Recording();
        };
      });
    }
  }

  Future<void> _startStep0Recording() async {
    final hasPerm = await _audio.hasPermission();
    if (!hasPerm) return;
    final path = await _audio.startRecording('blitz_target');
    setState(() {
      _isStep0Recording = true;
      _step0Seconds = 0;
      _originalAudioPath = path;
    });
    _step0Timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (mounted) {
        setState(() => _step0Seconds++);
        if (_step0Seconds >= 10) _stopStep0Recording();
      }
    });
  }

  Future<void> _stopStep0Recording() async {
    HapticFeedback.mediumImpact();
    _step0Timer?.cancel();
    final path = await _audio.stopRecording();
    if (path != null && mounted) {
      setState(() {
        _isStep0Recording = false;
        _originalAudioPath = path;
        _isProcessing = true;
      });

      // Reverse audio
      final revPath = await _audio.reverseAudio(path, 'blitz_target');
      if (mounted) {
        setState(() {
          _reversedAudioPath = revPath;
          _isProcessing = false;
          _step = 1;
          _listenCountdown = 12;
        });
        _startListenCountdown();
      }
    }
  }

  // --- STEP 1: QUICK LISTEN ---
  void _startListenCountdown() {
    _listenTimer?.cancel();
    _listenTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (mounted) {
        if (_listenCountdown > 1) {
          setState(() => _listenCountdown--);
        } else {
          timer.cancel();
          // Auto advance to recording
          _goToStep2();
        }
      }
    });
  }

  Future<void> _togglePlayReversed() async {
    if (_reversedAudioPath == null) return;
    HapticFeedback.selectionClick();
    if (_isPlaying) {
      await _audio.stop();
      setState(() => _isPlaying = false);
    } else {
      setState(() => _isPlaying = true);
      await _audio.playFile(_reversedAudioPath!, speed: 1.0);
    }
  }

  void _goToStep2() {
    HapticFeedback.heavyImpact();
    _listenTimer?.cancel();
    _audio.stop();
    setState(() {
      _isPlaying = false;
      _step = 2;
      _blitzElapsed = 0.0;
      _timeRanOut = false;
    });
  }

  void _onBlitzRecordPressed() {
    HapticFeedback.selectionClick();
    setState(() {
      _showCountdown = true;
      _onCountdownDone = () {
        setState(() => _showCountdown = false);
        _startBlitzRecording();
      };
    });
  }

  // --- STEP 2: BLITZ RECORDING WITH COUNTDOWN ---
  Future<void> _startBlitzRecording() async {
    final hasPerm = await _audio.hasPermission();
    if (!hasPerm) return;

    HapticFeedback.heavyImpact();
    final path = await _audio.startRecording('blitz_imitation');
    setState(() {
      _isBlitzRecording = true;
      _blitzElapsed = 0.0;
      _timeRanOut = false;
    });

    _clockPulseController.repeat(reverse: true);

    const tickIntervalMs = 100;
    _blitzTimer = Timer.periodic(const Duration(milliseconds: tickIntervalMs), (timer) async {
      if (!mounted) return;
      setState(() {
        _blitzElapsed += tickIntervalMs / 1000.0;
      });

      // Play tick sound every whole second
      if ((_blitzElapsed * 10).round() % 10 == 0) {
        _audio.playTick();
        HapticFeedback.selectionClick();
      }

      // Check if time ran out
      if (_blitzElapsed >= _blitzLimitSeconds) {
        timer.cancel();
        _timeRanOut = true;
        _clockPulseController.stop();
        _audio.playExplosion();
        HapticFeedback.heavyImpact();
        await _finishBlitzRecording();
      }
    });
  }

  Future<void> _finishBlitzRecording() async {
    _blitzTimer?.cancel();
    _clockPulseController.stop();
    final path = await _audio.stopRecording();
    if (path != null && mounted) {
      setState(() {
        _isBlitzRecording = false;
        _isProcessing = true;
      });

      // Reverse Player's imitation
      final reconPath = await _audio.reverseAudio(path, 'blitz_recon');

      // Calculate score
      ScoreResult scoreRes;
      if (_originalAudioPath != null) {
        scoreRes = await ScoringService.calculateScore(
          originalPath: _originalAudioPath!,
          reconstructedPath: reconPath,
        );
      } else {
        scoreRes = const ScoreResult(percentage: 75, title: 'ممتاز', comment: '', emoji: '', isWin: true);
      }

      // Calculate Speed Bonus
      int bonus = 0;
      if (!_timeRanOut) {
        final remaining = _blitzLimitSeconds - _blitzElapsed;
        if (remaining > 0) {
          bonus = (remaining * 4).round().clamp(5, 25);
        }
      }
      final totalScore = (scoreRes.percentage * 0.75 + bonus).round().clamp(10, 100);

      if (mounted) {
        setState(() {
          _reconstructedAudioPath = reconPath;
          _score = scoreRes;
          _speedBonus = bonus;
          _totalBlitzScore = totalScore;
          _isProcessing = false;
          _step = 3;
        });
        _audio.playChime();
      }
    }
  }

  // --- STEP 3: PLAYBACK & SAVE ---
  Future<void> _playTrack(String path) async {
    HapticFeedback.selectionClick();
    if (_activeAudioPlaying == path) {
      await _audio.stop();
      setState(() => _activeAudioPlaying = null);
    } else {
      setState(() => _activeAudioPlaying = path);
      await _audio.playFile(path);
    }
  }

  Future<void> _saveChallenge() async {
    if (_isSaved || _originalAudioPath == null || _reversedAudioPath == null || _reconstructedAudioPath == null) return;
    HapticFeedback.selectionClick();

    final now = DateTime.now();
    final formattedDate = '${now.day}/${now.month}/${now.year}';
    final formattedTime = '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';

    final challenge = SavedChallenge(
      id: now.millisecondsSinceEpoch.toString(),
      title: 'سباق ضد الوقت $formattedTime',
      date: formattedDate,
      originalPath: _originalAudioPath!,
      reversedPath: _reversedAudioPath!,
      reconstructedPath: _reconstructedAudioPath!,
      score: _totalBlitzScore,
      aiText: _activePrompt?.text ?? 'سباق خاطف',
      mode: 'timer',
    );

    await StorageService.saveChallenge(challenge);
    setState(() => _isSaved = true);
  }

  void _resetFlow() {
    HapticFeedback.lightImpact();
    _step0Timer?.cancel();
    _listenTimer?.cancel();
    _blitzTimer?.cancel();
    _clockPulseController.stop();
    _audio.stop();
    setState(() {
      _step = 0;
      _originalAudioPath = null;
      _reversedAudioPath = null;
      _reconstructedAudioPath = null;
      _isStep0Recording = false;
      _isPlaying = false;
      _isBlitzRecording = false;
      _blitzElapsed = 0.0;
      _timeRanOut = false;
      _score = null;
      _speedBonus = 0;
      _totalBlitzScore = 0;
      _isProcessing = false;
      _isSaved = false;
      _activeAudioPlaying = null;
      _activePrompt = PromptService.getRandomPrompt();
      _showCountdown = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bgLight,
      body: SafeArea(
        child: Stack(
          children: [
            Column(
              children: [
                // Top Header
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  GestureDetector(
                    onTap: () {
                      HapticFeedback.selectionClick();
                      Navigator.pop(context);
                    },
                    child: Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        shape: BoxShape.circle,
                        border: Border.all(color: AppColors.border, width: 0.8),
                      ),
                      child: const Icon(Icons.arrow_forward_rounded, size: 18, color: AppColors.textPrimary),
                    ),
                  ),
                  Column(
                    children: [
                      const Text(
                        'تحدي ضد الوقت',
                        style: TextStyle(
                          color: AppColors.textPrimary,
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        'سباق الثواني الخاطف · خطوة ${_step + 1} من 4',
                        style: const TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                      color: AppColors.timerPrimary,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Text(
                      '$_blitzLimitSeconds ثوانٍ',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // Step Progress Bar
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
              child: Row(
                children: List.generate(4, (index) {
                  final isActive = index <= _step;
                  return Expanded(
                    child: Container(
                      height: 3,
                      margin: EdgeInsets.only(left: index < 3 ? 6 : 0),
                      decoration: BoxDecoration(
                        color: isActive ? AppColors.timerPrimary : AppColors.border,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  );
                }),
              ),
            ),

            // Main Body
            Expanded(
              child: _isProcessing
                  ? const Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          CircularProgressIndicator(strokeWidth: 2, color: AppColors.timerPrimary),
                          SizedBox(height: 16),
                          Text(
                            'جاري معالجة السرعة وعكس الصوت...',
                            style: TextStyle(
                              color: AppColors.textSecondary,
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    )
                  : SingleChildScrollView(
                      padding: const EdgeInsets.all(20),
                      child: _buildCurrentStepContent(),
                    ),
            ),
          ],
        ),
        if (_showCountdown)
          Positioned.fill(
            child: ReadyCountdownOverlay(
              title: 'استعد لسباق الوقت!',
              onCountdownComplete: () {
                _onCountdownDone?.call();
              },
              onCancel: () {
                setState(() => _showCountdown = false);
              },
            ),
          ),
      ],
    ),
  ),
);
  }

  Widget _buildCurrentStepContent() {
    switch (_step) {
      case 0:
        return _buildStep0SetupAndTarget();
      case 1:
        return _buildStep1QuickListen();
      case 2:
        return _buildStep2BlitzRecording();
      case 3:
      default:
        return _buildStep3BlitzScore();
    }
  }

  // --- STEP 0 WIDGET ---
  Widget _buildStep0SetupAndTarget() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Mode Banner
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.border, width: 0.8),
          ),
          child: Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: const Color(0xFFF1F5F9),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(Icons.timer_rounded, size: 20, color: AppColors.textPrimary),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'مود السرعة والتكتكة',
                      style: TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      'سجل الجملة.. واللاعب التاني لازم يقلد المعكوس قبل ما العداد يصفر!',
                      style: TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w400,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),

        // Duration selector
        const Text(
          'اختر مهلة التقليد الخاطفة:',
          style: TextStyle(
            color: AppColors.textPrimary,
            fontSize: 13,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            _buildDurationChip(5, '5 ثوانٍ', 'بونص أعلى'),
            const SizedBox(width: 8),
            _buildDurationChip(7, '7 ثوانٍ', 'متوازن قياسي'),
            const SizedBox(width: 8),
            _buildDurationChip(10, '10 ثوانٍ', 'مهلة كافية'),
          ],
        ),
        const SizedBox(height: 20),

        // Prompt Card
        if (_activePrompt != null)
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.border, width: 0.8),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF1F5F9),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        _activePrompt!.category,
                        style: const TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    GestureDetector(
                      onTap: _nextPrompt,
                      behavior: HitTestBehavior.opaque,
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.refresh_rounded, size: 14, color: AppColors.timerPrimary),
                          SizedBox(width: 4),
                          Text(
                            'جملة تانية',
                            style: TextStyle(
                              color: AppColors.timerPrimary,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  '«${_activePrompt!.text}»',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        const SizedBox(height: 36),

        // Record Button
        Center(
          child: Column(
            children: [
              GestureDetector(
                onTap: _onStep0RecordPressed,
                child: Container(
                  width: 84,
                  height: 84,
                  decoration: BoxDecoration(
                    color: _isStep0Recording ? Colors.red.shade600 : AppColors.timerPrimary,
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: (_isStep0Recording ? Colors.red : AppColors.timerPrimary).withAlpha(60),
                        blurRadius: 18,
                        spreadRadius: 2,
                      ),
                    ],
                  ),
                  child: Icon(
                    _isStep0Recording ? Icons.stop_rounded : Icons.mic_none_rounded,
                    color: Colors.white,
                    size: 38,
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Text(
                _isStep0Recording
                    ? 'جاري التسجيل.. ($_step0Seconds ثانية) - اضغط للإيقاف'
                    : 'اضغط وسجّل جملة التحدي الخاطف',
                style: TextStyle(
                  color: _isStep0Recording ? Colors.red.shade700 : AppColors.textPrimary,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildDurationChip(int seconds, String label, String sublabel) {
    final isSelected = _blitzLimitSeconds == seconds;
    return Expanded(
      child: GestureDetector(
        onTap: () {
          HapticFeedback.selectionClick();
          setState(() => _blitzLimitSeconds = seconds);
        },
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
          decoration: BoxDecoration(
            color: isSelected ? AppColors.timerPrimary : Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: isSelected ? AppColors.timerPrimary : AppColors.border,
              width: 1,
            ),
          ),
          child: Column(
            children: [
              Text(
                label,
                style: TextStyle(
                  color: isSelected ? Colors.white : AppColors.textPrimary,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                sublabel,
                style: TextStyle(
                  color: isSelected ? Colors.white70 : AppColors.textSecondary,
                  fontSize: 10,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // --- STEP 1 WIDGET ---
  Widget _buildStep1QuickListen() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Hurry Banner
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            color: Colors.amber.shade50,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.amber.shade200, width: 0.8),
          ),
          child: Row(
            children: [
              const Icon(Icons.flash_on_rounded, color: Colors.amber, size: 22),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'استماع سريع قبل السباق!',
                      style: TextStyle(
                        color: Color(0xFF78350F),
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      'الانتقال التلقائي بعد $_listenCountdown ثوانٍ أو اضغط ابدأ فوراً.',
                      style: const TextStyle(
                        color: Color(0xFF92400E),
                        fontSize: 11,
                        fontWeight: FontWeight.w400,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                width: 32,
                height: 32,
                decoration: const BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                ),
                alignment: Alignment.center,
                child: Text(
                  '$_listenCountdown',
                  style: const TextStyle(
                    color: Color(0xFF78350F),
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),

        // Waveform Box
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: AppColors.border, width: 0.8),
          ),
          child: Column(
            children: [
              const Text(
                'الطلاسم الصوتية المعكوسة',
                style: TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 6),
              const Text(
                'ركز في مخارج الحروف وسرعة النطق لأن العداد هيبدأ فوراً',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 11.5,
                ),
              ),
              const SizedBox(height: 20),
              MinimalistWaveform(
                isPlaying: _isPlaying,
                barCount: 28,
                color: AppColors.timerPrimary,
                height: 48,
                showLiveBadge: true,
                liveLabel: 'جاري تشغيل الطلاسم الآن',
              ),
              const SizedBox(height: 20),
              GestureDetector(
                onTap: _togglePlayReversed,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                  decoration: BoxDecoration(
                    color: AppColors.timerPrimary,
                    borderRadius: BorderRadius.circular(24),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      MiniEqualizerIcon(
                        isPlaying: _isPlaying,
                        color: Colors.white,
                        size: 16,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        _isPlaying ? 'إيقاف مؤقت' : 'اسمع الطلاسم المعكوسة',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 32),

        // Proceed Button
        ElevatedButton(
          onPressed: _goToStep2,
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.timerPrimary,
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(vertical: 14),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Text(
                'جاهز للسباق! شغّل عداد التسجيل',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
              ),
              const SizedBox(width: 8),
              Text(
                '($_blitzLimitSeconds ثوانٍ)',
                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: Colors.white70),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // --- STEP 2 WIDGET ---
  Widget _buildStep2BlitzRecording() {
    final remaining = math.max(0.0, _blitzLimitSeconds - _blitzElapsed);
    final progress = (_blitzElapsed / _blitzLimitSeconds).clamp(0.0, 1.0);

    Color timerColor = AppColors.timerPrimary;
    if (_isBlitzRecording) {
      if (remaining <= 2.5) {
        timerColor = Colors.red.shade700;
      } else if (remaining <= 4.0) {
        timerColor = Colors.amber.shade700;
      }
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Live Circular Countdown
        Center(
          child: SizedBox(
            width: 220,
            height: 220,
            child: Stack(
              alignment: Alignment.center,
              children: [
                SizedBox(
                  width: 200,
                  height: 200,
                  child: CircularProgressIndicator(
                    value: _isBlitzRecording ? (1.0 - progress) : 1.0,
                    strokeWidth: 10,
                    backgroundColor: const Color(0xFFE2E8F0),
                    color: timerColor,
                  ),
                ),
                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      _isBlitzRecording ? remaining.toStringAsFixed(1) : '$_blitzLimitSeconds.0',
                      style: TextStyle(
                        color: timerColor,
                        fontSize: 42,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -1,
                      ),
                    ),
                    const Text(
                      'ثانية متبقية',
                      style: TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 28),

        // Live Action
        Center(
          child: Column(
            children: [
              if (!_isBlitzRecording)
                ElevatedButton(
                  onPressed: _onBlitzRecordPressed,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.timerPrimary,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 36, vertical: 16),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.play_arrow_rounded, size: 24),
                      SizedBox(width: 8),
                      Text(
                        'ابدأ عداد التسجيل الآن!',
                        style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                      ),
                    ],
                  ),
                )
              else
                ElevatedButton(
                  onPressed: _finishBlitzRecording,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.red.shade600,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 36, vertical: 16),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.stop_rounded, size: 24),
                      SizedBox(width: 8),
                      Text(
                        'لحقت! وقّف التسجيل واحسب السكور',
                        style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                      ),
                    ],
                  ),
                ),
              const SizedBox(height: 12),
              Text(
                _isBlitzRecording
                  ? 'سجّل بسرعة قبل ما العداد ينتهي!'
                  : 'التسجيل هيبدأ فوراً أول ما تضغط على الزر',
                style: const TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // --- STEP 3 WIDGET ---
  Widget _buildStep3BlitzScore() {
    String speedTitle = 'برق خاطف';
    if (_speedBonus == 0) {
      speedTitle = 'على الحافة (انتهى الوقت)';
    } else if (_speedBonus < 12) {
      speedTitle = 'تكتكة سريعة';
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Grand Blitz Score Card
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: AppColors.border, width: 0.8),
          ),
          child: Column(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                decoration: BoxDecoration(
                  color: const Color(0xFFF1F5F9),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  speedTitle,
                  style: const TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                '$_totalBlitzScore',
                style: const TextStyle(
                  color: AppColors.timerPrimary,
                  fontSize: 54,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -1,
                ),
              ),
              const Text(
                'السكور الإجمالي الخاطف',
                style: TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 18),
              const Divider(height: 1),
              const SizedBox(height: 14),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  Column(
                    children: [
                      Text(
                        '${_score?.percentage ?? 75}%',
                        style: const TextStyle(
                          color: AppColors.textPrimary,
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      const Text(
                        'دقة النطق',
                        style: TextStyle(color: AppColors.textSecondary, fontSize: 11),
                      ),
                    ],
                  ),
                  Container(width: 1, height: 30, color: AppColors.border),
                  Column(
                    children: [
                      Text(
                        '+$_speedBonus',
                        style: const TextStyle(
                          color: Colors.green,
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      const Text(
                        'بونص السرعة',
                        style: TextStyle(color: AppColors.textSecondary, fontSize: 11),
                      ),
                    ],
                  ),
                  Container(width: 1, height: 30, color: AppColors.border),
                  Column(
                    children: [
                      Text(
                        '${_blitzElapsed.toStringAsFixed(1)}ث',
                        style: const TextStyle(
                          color: AppColors.textPrimary,
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      const Text(
                        'وقت الإنجاز',
                        style: TextStyle(color: AppColors.textSecondary, fontSize: 11),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),

        // Secret Revealed
        if (_activePrompt != null)
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.border, width: 0.8),
            ),
            child: Column(
              children: [
                const Text(
                  'الجملة التي تم تحديها:',
                  style: TextStyle(color: AppColors.textSecondary, fontSize: 11),
                ),
                const SizedBox(height: 4),
                Text(
                  '«${_activePrompt!.text}»',
                  style: const TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        const SizedBox(height: 18),

        // Audio comparison
        if (_originalAudioPath != null && _reconstructedAudioPath != null)
          Column(
            children: [
              _buildAudioTile(
                title: 'صوت التحدي الأصلي',
                path: _originalAudioPath!,
                isPlaying: _activeAudioPlaying == _originalAudioPath,
              ),
              const SizedBox(height: 8),
              _buildAudioTile(
                title: 'تقليدك الخاطف (بعد ما اتعكس)',
                path: _reconstructedAudioPath!,
                isPlaying: _activeAudioPlaying == _reconstructedAudioPath,
              ),
            ],
          ),
        const SizedBox(height: 24),

        // Actions
        Row(
          children: [
            Expanded(
              child: OutlinedButton(
                onPressed: _resetFlow,
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.textPrimary,
                  side: const BorderSide(color: AppColors.border),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                ),
                child: const Text('سباق جديد', style: TextStyle(fontWeight: FontWeight.w600)),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: ElevatedButton(
                onPressed: _isSaved ? null : _saveChallenge,
                style: ElevatedButton.styleFrom(
                  backgroundColor: _isSaved ? Colors.green : AppColors.timerPrimary,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                ),
                child: Text(
                  _isSaved ? 'تم الحفظ في الأرشيف' : 'حفظ الجولة الخاطفة',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildAudioTile({
    required String title,
    required String path,
    required bool isPlaying,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: isPlaying ? AppColors.timerPrimary.withAlpha(12) : Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isPlaying ? AppColors.timerPrimary : AppColors.border,
          width: isPlaying ? 1.2 : 0.8,
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              if (isPlaying) ...[
                MiniEqualizerIcon(
                  isPlaying: true,
                  size: 14,
                  color: AppColors.timerPrimary,
                ),
                const SizedBox(width: 8),
              ],
              Text(
                title,
                style: TextStyle(
                  color: isPlaying ? AppColors.timerPrimary : AppColors.textPrimary,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          GestureDetector(
            onTap: () => _playTrack(path),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: isPlaying ? AppColors.timerPrimary : const Color(0xFFF1F5F9),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  MiniEqualizerIcon(
                    isPlaying: isPlaying,
                    size: 14,
                    color: isPlaying ? Colors.white : AppColors.textPrimary,
                  ),
                  const SizedBox(width: 5),
                  Text(
                    isPlaying ? 'إيقاف' : 'استمع',
                    style: TextStyle(
                      color: isPlaying ? Colors.white : AppColors.textPrimary,
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
