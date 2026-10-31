import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:audioplayers/audioplayers.dart';
import '../services/audio_effects_service.dart';
import '../services/audio_manager.dart';
import '../services/prompt_service.dart';
import '../services/scoring_service.dart';
import '../services/storage_service.dart';
import '../theme/app_theme.dart';
import '../widgets/minimalist_waveform.dart';
import '../widgets/mini_equalizer_icon.dart';
import '../widgets/ready_countdown_overlay.dart';

class RecordChallengeScreen extends StatefulWidget {
  final int initialStep;
  final String gameMode; // 'classic', 'timer', 'party', 'effects'
  final SavedChallenge? initialChallenge;

  const RecordChallengeScreen({
    super.key,
    this.initialStep = 0,
    this.gameMode = 'classic',
    this.initialChallenge,
  });

  @override
  State<RecordChallengeScreen> createState() => _RecordChallengeScreenState();
}

class _RecordChallengeScreenState extends State<RecordChallengeScreen> with SingleTickerProviderStateMixin {
  final AudioManager _audio = AudioManager();

  // Steps:
  // 0: تسجيل الصوت الأول (اللاعب الأول)
  // 1: استماع الطلاسم المعكوسة (اللاعب الثاني أو المتسابق الحالي)
  // 2: تسجيل تقليد الطلاسم (اللاعب الثاني أو المتسابق الحالي)
  // 3: النتيجة والسكور والمقارنة ولوحة صدارة الشلّة
  int _step = 0;

  // File paths
  String? _originalAudioPath;
  String? _reversedAudioPath;
  String? _imitationAudioPath;
  String? _reconstructedAudioPath;

  // Recording state
  bool _isRecording = false;
  int _recordSeconds = 0;
  Timer? _recordTimer;
  DateTime? _recordStartTime;

  // Playback state
  String? _activeAudioPath;
  double _playbackSpeed = 1.0;
  StreamSubscription<PlayerState>? _playerSub;

  // Score & Processing
  ScoreResult? _score;
  bool _isProcessing = false;
  bool _isSaved = false;

  // Feature 1: Prompt Suggestions
  ChallengePrompt? _activePrompt;
  bool _showPromptBox = false;

  // Feature 2: Timer Mode
  int _timerDuration = 0; // 0 = unlimited, 7 = 7 seconds, 5 = 5 seconds
  int _timerRemaining = 0;
  Timer? _countdownTimer;

  // Feature 3: Voice Effects on Reversed Gibberish
  VoiceEffectType _selectedVoiceEffect = VoiceEffectType.normal;
  final Map<VoiceEffectType, String> _effectAudioPaths = {};

  // Feature 5 (in prompt list): Multiplayer Pass & Play
  final List<PlayerAttempt> _attempts = [];
  String _currentPlayerName = 'اللاعب 2';

  // Motion: Calm recording pulse
  late final AnimationController _recordPulseController;

  // 3-2-1 Countdown State
  bool _showCountdown = false;
  VoidCallback? _onCountdownDone;

  String get _modeLabel {
    switch (widget.gameMode) {
      case 'timer':
        return 'مود ضد الوقت';
      case 'party':
        return 'مود الشلّة';
      case 'effects':
        return 'مود المؤثرات';
      case 'classic':
      default:
        return 'المود الكلاسيكي';
    }
  }

  @override
  void initState() {
    super.initState();
    if (widget.initialChallenge != null) {
      final ch = widget.initialChallenge!;
      _step = 3;
      _originalAudioPath = ch.originalPath;
      _reversedAudioPath = ch.reversedPath;
      _reconstructedAudioPath = ch.reconstructedPath;
      _score = ScoreResult(percentage: ch.score, title: 'ممتاز', comment: '', emoji: '', isWin: true);
      _activePrompt = ChallengePrompt(text: ch.aiText, category: 'تحدي محفوظ', tip: '');
      _isSaved = true;
    } else {
      _step = widget.initialStep;
      _activePrompt = PromptService.getRandomPrompt();
      _showPromptBox = true;
    }

    if (widget.gameMode == 'timer') {
      _timerDuration = 7;
    } else if (widget.gameMode == 'effects') {
      _selectedVoiceEffect = VoiceEffectType.robot;
    }

    _recordPulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1000),
    );

    _playerSub = _audio.onPlayerStateChanged.listen((state) {
      if (state == PlayerState.completed || state == PlayerState.stopped) {
        if (mounted) setState(() => _activeAudioPath = null);
      }
    });
  }

  @override
  void dispose() {
    _recordTimer?.cancel();
    _countdownTimer?.cancel();
    _playerSub?.cancel();
    _recordPulseController.dispose();
    _audio.stop();
    super.dispose();
  }

  void _resetFlow() {
    HapticFeedback.lightImpact();
    _audio.stop();
    _recordTimer?.cancel();
    _countdownTimer?.cancel();
    _recordPulseController.animateTo(0.0, duration: const Duration(milliseconds: 150));
    setState(() {
      _step = 0;
      _originalAudioPath = null;
      _reversedAudioPath = null;
      _imitationAudioPath = null;
      _reconstructedAudioPath = null;
      _score = null;
      _isRecording = false;
      _isProcessing = false;
      _activeAudioPath = null;
      _isSaved = false;
      _playbackSpeed = 1.0;
      _recordSeconds = 0;
      _recordStartTime = null;
      _attempts.clear();
      _currentPlayerName = 'اللاعب 2';
      if (widget.gameMode == 'timer') {
        _timerDuration = 7;
      } else {
        _timerDuration = 0;
      }
      if (widget.gameMode == 'effects') {
        _selectedVoiceEffect = VoiceEffectType.robot;
      } else {
        _selectedVoiceEffect = VoiceEffectType.normal;
      }
      _effectAudioPaths.clear();
      _timerRemaining = 0;
    });
  }

  void _handleBack() {
    _audio.stop();
    _recordTimer?.cancel();
    _countdownTimer?.cancel();
    _recordPulseController.animateTo(0.0, duration: const Duration(milliseconds: 150));
    HapticFeedback.selectionClick();

    if (_step == 0) {
      Navigator.pop(context);
    } else if (_step == 1) {
      setState(() {
        _activeAudioPath = null;
        _step = 0;
      });
    } else if (_step == 2) {
      setState(() {
        _isRecording = false;
        _activeAudioPath = null;
        _step = 1;
      });
    } else {
      Navigator.pop(context);
    }
  }

  // --- PROMPT SUGGESTION METHODS ---
  void _cyclePrompt() {
    HapticFeedback.selectionClick();
    setState(() {
      _activePrompt = PromptService.getRandomPrompt(_activePrompt?.text);
      _showPromptBox = true;
    });
  }

  void _togglePromptBox() {
    HapticFeedback.selectionClick();
    setState(() {
      _showPromptBox = !_showPromptBox;
      if (_showPromptBox && _activePrompt == null) {
        _activePrompt = PromptService.getRandomPrompt();
      }
    });
  }

  // --- STEP 0: RECORD ORIGINAL ---

  void _onOriginalRecordTap() {
    if (_isRecording) {
      _stopOriginalRecording();
    } else {
      HapticFeedback.selectionClick();
      setState(() {
        _showCountdown = true;
        _onCountdownDone = () {
          setState(() => _showCountdown = false);
          _startOriginalRecording();
        };
      });
    }
  }

  Future<void> _startOriginalRecording() async {
    final hasPerm = await _audio.hasPermission();
    if (!hasPerm) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('يرجى تفعيل صلاحية الميكروفون من إعدادات الهاتف لبدء التسجيل'),
            duration: Duration(seconds: 3),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
      return;
    }

    await _audio.stop();
    setState(() => _activeAudioPath = null);
    HapticFeedback.selectionClick();

    try {
      await _audio.startRecording('orig');
      setState(() {
        _isRecording = true;
        _recordSeconds = 0;
        _recordStartTime = DateTime.now();
      });

      _recordPulseController.repeat(reverse: true);

      _recordTimer?.cancel();
      _recordTimer = Timer.periodic(const Duration(seconds: 1), (t) {
        if (mounted) setState(() => _recordSeconds++);
      });
    } catch (_) {
      setState(() => _isRecording = false);
      _recordPulseController.animateTo(0.0);
    }
  }

  Future<void> _stopOriginalRecording() async {
    _recordTimer?.cancel();
    _recordPulseController.animateTo(0.0, duration: const Duration(milliseconds: 180));
    HapticFeedback.selectionClick();

    final durationMs = _recordStartTime != null
        ? DateTime.now().difference(_recordStartTime!).inMilliseconds
        : _recordSeconds * 1000;

    // Guard: Prevent very short accidental taps (< 0.5s)
    if (durationMs < 500) {
      try {
        await _audio.stopRecording();
      } catch (_) {}
      if (mounted) {
        setState(() {
          _isRecording = false;
          _isProcessing = false;
          _recordSeconds = 0;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('التسجيل قصير جداً، سجّل كلمة أو جملة واضحة'),
            duration: Duration(seconds: 2),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
      return;
    }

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

      // Automatically reverse audio
      final rev = await _audio.reverseAudio(path, 'rev');
      _reversedAudioPath = rev;
      _effectAudioPaths.clear();

      if (mounted) {
        setState(() {
          _isProcessing = false;
          _step = 1; // الانتقال لصفحة الاستماع
        });
      }
    } catch (_) {
      if (mounted) setState(() => _isProcessing = false);
    }
  }

  // --- STEP 1: LISTEN REVERSED WITH VOICE EFFECTS ---

  Future<void> _playReversedAudioWithEffect(VoiceEffectType effect) async {
    if (_reversedAudioPath == null) return;
    HapticFeedback.selectionClick();

    if (_activeAudioPath != null) {
      await _audio.stop();
      if (_selectedVoiceEffect == effect && _activeAudioPath == (_effectAudioPaths[effect] ?? _reversedAudioPath)) {
        setState(() => _activeAudioPath = null);
        return;
      }
    }

    setState(() {
      _selectedVoiceEffect = effect;
      _activeAudioPath = 'loading';
    });

    String path = _reversedAudioPath!;
    if (effect.requiresPcmProcessing) {
      if (!_effectAudioPaths.containsKey(effect)) {
        path = await AudioEffectsService.getAudioWithEffect(
          inputPath: _reversedAudioPath!,
          effect: effect,
          outputKey: 'rev_${DateTime.now().millisecondsSinceEpoch}',
        );
        _effectAudioPaths[effect] = path;
      } else {
        path = _effectAudioPaths[effect]!;
      }
    }

    if (mounted) {
      setState(() => _activeAudioPath = path);
      await _audio.playFile(path, speed: effect.playbackRate * _playbackSpeed);
    }
  }

  Future<void> _togglePlayReversed() async {
    await _playReversedAudioWithEffect(_selectedVoiceEffect);
  }

  Future<void> _toggleSpeed() async {
    HapticFeedback.selectionClick();
    final nextSpeed = _playbackSpeed == 1.0 ? 0.7 : 1.0;
    setState(() => _playbackSpeed = nextSpeed);
    if (_activeAudioPath != null && _activeAudioPath != 'loading') {
      await _audio.setSpeed(nextSpeed * _selectedVoiceEffect.playbackRate);
    }
  }

  void _goToImitationStep() {
    _audio.stop();
    HapticFeedback.selectionClick();
    setState(() {
      _activeAudioPath = null;
      _step = 2; // الانتقال لصفحة تسجيل التقليد
    });
  }

  void _goBackToOriginal() {
    _audio.stop();
    HapticFeedback.selectionClick();
    setState(() {
      _activeAudioPath = null;
      _step = 0;
    });
  }

  // --- STEP 2: RECORD IMITATION ONLY WITH TIMER MODE ---

  void _goBackToListen() {
    _audio.stop();
    _recordTimer?.cancel();
    _countdownTimer?.cancel();
    _recordPulseController.animateTo(0.0);
    HapticFeedback.selectionClick();
    setState(() {
      _isRecording = false;
      _activeAudioPath = null;
      _step = 1;
    });
  }

  void _onImitationRecordTap() {
    if (_isRecording) {
      _stopImitationRecording();
    } else {
      HapticFeedback.selectionClick();
      setState(() {
        _showCountdown = true;
        _onCountdownDone = () {
          setState(() => _showCountdown = false);
          _startImitationRecording();
        };
      });
    }
  }

  Future<void> _startImitationRecording() async {
    final hasPerm = await _audio.hasPermission();
    if (!hasPerm) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('يرجى تفعيل صلاحية الميكروفون من إعدادات الهاتف لبدء التسجيل'),
            duration: Duration(seconds: 3),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
      return;
    }

    await _audio.stop();
    setState(() => _activeAudioPath = null);
    HapticFeedback.selectionClick();

    try {
      await _audio.startRecording('imit');
      setState(() {
        _isRecording = true;
        _recordSeconds = 0;
        _recordStartTime = DateTime.now();
        if (_timerDuration > 0) {
          _timerRemaining = _timerDuration;
        }
      });

      _recordPulseController.repeat(reverse: true);

      _recordTimer?.cancel();
      _recordTimer = Timer.periodic(const Duration(seconds: 1), (t) {
        if (mounted) setState(() => _recordSeconds++);
      });

      // Timer Mode: Countdown logic
      if (_timerDuration > 0) {
        _countdownTimer?.cancel();
        _countdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
          if (!mounted || !_isRecording) {
            timer.cancel();
            return;
          }
          if (_timerRemaining > 1) {
            setState(() => _timerRemaining--);
            if (_timerRemaining <= 3) {
              HapticFeedback.selectionClick();
              _audio.playTick();
            }
          } else {
            timer.cancel();
            setState(() => _timerRemaining = 0);
            HapticFeedback.heavyImpact();
            _stopImitationRecording();
          }
        });
      }
    } catch (_) {
      setState(() => _isRecording = false);
      _recordPulseController.animateTo(0.0);
    }
  }

  Future<void> _stopImitationRecording() async {
    _recordTimer?.cancel();
    _countdownTimer?.cancel();
    _recordPulseController.animateTo(0.0, duration: const Duration(milliseconds: 180));
    HapticFeedback.selectionClick();

    final durationMs = _recordStartTime != null
        ? DateTime.now().difference(_recordStartTime!).inMilliseconds
        : _recordSeconds * 1000;

    // Guard: Prevent very short accidental taps (< 0.5s)
    if (durationMs < 500) {
      try {
        await _audio.stopRecording();
      } catch (_) {}
      if (mounted) {
        setState(() {
          _isRecording = false;
          _isProcessing = false;
          _recordSeconds = 0;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('التسجيل قصير جداً، سجّل كلمة أو جملة واضحة'),
            duration: Duration(seconds: 2),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
      return;
    }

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

      // Add attempt to multiplayer attempts
      final newAttempt = PlayerAttempt(
        playerName: _currentPlayerName,
        imitationPath: path,
        reconstructedPath: recon,
        score: res.percentage,
      );

      final existingIndex = _attempts.indexWhere((a) => a.playerName == _currentPlayerName);
      if (existingIndex >= 0) {
        _attempts[existingIndex] = newAttempt;
      } else {
        _attempts.add(newAttempt);
      }

      if (mounted) {
        setState(() {
          _score = res;
          _isProcessing = false;
          _step = 3; // الانتقال لصفحة النتيجة
        });
      }
    } catch (_) {
      if (mounted) setState(() => _isProcessing = false);
    }
  }

  // --- STEP 3: RESULT, RETRY, MULTIPLAYER & ARCHIVE ---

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

  Future<void> _togglePlayReconstructed([String? path]) async {
    final targetPath = path ?? _reconstructedAudioPath;
    if (targetPath == null) return;
    HapticFeedback.selectionClick();

    if (_activeAudioPath == targetPath) {
      await _audio.stop();
      setState(() => _activeAudioPath = null);
    } else {
      setState(() => _activeAudioPath = targetPath);
      await _audio.playFile(targetPath);
    }
  }

  void _retryImitation() {
    _audio.stop();
    HapticFeedback.selectionClick();
    setState(() {
      _imitationAudioPath = null;
      _reconstructedAudioPath = null;
      _score = null;
      _isSaved = false;
      _activeAudioPath = null;
      _isRecording = false;
      _isProcessing = false;
      _recordSeconds = 0;
      _recordStartTime = null;
      _step = 2; // إعادة المحاولة لنفس الكلمة مباشرة!
    });
  }

  void _promptNewPlayerTurn() {
    final controller = TextEditingController(text: 'اللاعب ${_attempts.length + 2}');
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text(
          'تحدي لاعب جديد في نفس الجولة',
          style: TextStyle(
            color: AppColors.textPrimary,
            fontSize: 16,
            fontWeight: FontWeight.w600,
          ),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'اكتب اسم صاحبك اللي عليه الدور يسمع نفس الطلاسم ويحاول يقلدها:',
              style: TextStyle(
                color: AppColors.textSecondary,
                fontSize: 13,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: controller,
              autofocus: true,
              style: const TextStyle(
                color: AppColors.textPrimary,
                fontSize: 15,
                fontWeight: FontWeight.w600,
              ),
              decoration: InputDecoration(
                filled: true,
                fillColor: AppColors.bgLight,
                contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: AppColors.border),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: _modePrimaryColor, width: 1.5),
                ),
                hintText: 'اسم اللاعب',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('إلغاء', style: TextStyle(color: AppColors.textSecondary)),
          ),
          TextButton(
            onPressed: () {
              final name = controller.text.trim();
              Navigator.pop(ctx);
              _startNewPlayerTurn(name.isEmpty ? 'اللاعب ${_attempts.length + 2}' : name);
            },
            child: Text('ابدأ الدور', style: TextStyle(color: _modePrimaryColor, fontWeight: FontWeight.w700)),
          ),
        ],
      ),
    );
  }

  void _startNewPlayerTurn(String newName) {
    _audio.stop();
    HapticFeedback.selectionClick();
    setState(() {
      _currentPlayerName = newName;
      _imitationAudioPath = null;
      _reconstructedAudioPath = null;
      _score = null;
      _activeAudioPath = null;
      _isRecording = false;
      _isProcessing = false;
      _recordSeconds = 0;
      _recordStartTime = null;
      _step = 1; // Transition to Listen step for the new player!
    });
  }

  Future<void> _saveToArchive() async {
    if (_originalAudioPath == null || _isSaved) return;

    final now = DateTime.now();
    final timeStr = '${now.hour}:${now.minute.toString().padLeft(2, '0')}';
    final dateStr = '${now.day}/${now.month}/${now.year}';

    final bestScore = _attempts.isNotEmpty
        ? _attempts.map((a) => a.score).reduce((a, b) => a > b ? a : b)
        : (_score?.percentage ?? 80);

    String roundTitle;
    if (_activePrompt != null && _activePrompt!.text.isNotEmpty) {
      roundTitle = _activePrompt!.text.length > 22
          ? '${_activePrompt!.text.substring(0, 22)}...'
          : _activePrompt!.text;
    } else {
      roundTitle = 'تحدي $timeStr';
    }

    final challenge = SavedChallenge(
      id: now.millisecondsSinceEpoch.toString(),
      title: roundTitle,
      date: dateStr,
      originalPath: _originalAudioPath!,
      reversedPath: _reversedAudioPath ?? '',
      reconstructedPath: _reconstructedAudioPath ?? '',
      score: bestScore,
      aiText: '',
      attempts: List.from(_attempts),
      mode: widget.gameMode,
    );

    await StorageService.saveChallenge(challenge);
    HapticFeedback.mediumImpact();

    if (mounted) {
      setState(() => _isSaved = true);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('تم حفظ الجولة مع جميع محاولات الشلّة في الأرشيف'),
          duration: Duration(seconds: 2),
        ),
      );
    }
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
                _buildHeader(),
                _buildModeBanner(),
                Expanded(
                  child: _isProcessing
                      ? const Center(
                          child: SizedBox(
                            width: 24,
                            height: 24,
                            child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.textPrimary),
                          ),
                        )
                      : AnimatedSwitcher(
                          duration: const Duration(milliseconds: 240),
                          switchInCurve: Curves.easeOutCubic,
                          switchOutCurve: Curves.easeInCubic,
                          transitionBuilder: (child, animation) {
                            return FadeTransition(
                              opacity: animation,
                              child: SlideTransition(
                                position: Tween<Offset>(
                                  begin: const Offset(0.0, 0.02),
                                  end: Offset.zero,
                                ).animate(animation),
                                child: child,
                              ),
                            );
                          },
                          child: _buildStepView(),
                        ),
                ),
              ],
            ),
            if (_showCountdown)
              Positioned.fill(
                child: ReadyCountdownOverlay(
                  title: 'استعد للتسجيل...',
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

  Color get _modePrimaryColor {
    switch (widget.gameMode) {
      case 'timer': return AppColors.timerPrimary;
      case 'party': return AppColors.partyPrimary;
      case 'effects': return AppColors.effectsPrimary;
      case 'classic':
      default: return AppColors.classicPrimary;
    }
  }

  Color get _modeDarkColor {
    switch (widget.gameMode) {
      case 'timer': return AppColors.timerDark;
      case 'party': return AppColors.partyDark;
      case 'effects': return AppColors.effectsDark;
      case 'classic':
      default: return AppColors.classicDark;
    }
  }

  Widget _buildModeBanner() {
    IconData icon;
    String title;
    String description;
    Color accentColor = _modePrimaryColor;

    switch (widget.gameMode) {
      case 'timer':
        icon = Icons.timer_rounded;
        title = 'تحدي ضد الوقت';
        description = 'مهلة 7 ثوانٍ وتكتكة سريعة للتقليد';
        break;
      case 'party':
        icon = Icons.groups_rounded;
        title = 'تحدي الشلّة (Pass & Play)';
        description = 'تنافس بين الصحاب على لوحة صدارة السكور';
        break;
      case 'effects':
        icon = Icons.graphic_eq_rounded;
        title = 'الطلاسم الفضائية';
        description = 'مؤثرات الروبوت والصدى ونبرات الصوت المضحكة';
        break;
      case 'classic':
      default:
        icon = Icons.mic_rounded;
        title = 'المود الكلاسيكي (1 ضد 1)';
        description = 'اللاعب 1 ضد اللاعب 2 · فك الطلاسم براحتك';
        break;
    }

    return Container(
      margin: const EdgeInsets.fromLTRB(20, 10, 20, 0),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border, width: 0.8),
      ),
      child: Row(
        children: [
          Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(
              color: accentColor.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(9),
              border: Border.all(color: accentColor.withValues(alpha: 0.2), width: 0.8),
            ),
            child: Icon(icon, size: 16, color: accentColor),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  description,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 11,
                    fontWeight: FontWeight.w400,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeader() {
    String stepTitle;
    switch (_step) {
      case 0:
        stepTitle = 'تسجيل الجملة';
        break;
      case 1:
        stepTitle = 'اسمع الطلاسم';
        break;
      case 2:
        stepTitle = 'سجّل التقليد';
        break;
      case 3:
      default:
        stepTitle = 'النتيجة والسكور';
        break;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
      decoration: const BoxDecoration(
        color: AppColors.bgLight,
        border: Border(bottom: BorderSide(color: AppColors.border, width: 0.8)),
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Row(
                  children: [
                    GestureDetector(
                      onTap: _handleBack,
                      behavior: HitTestBehavior.opaque,
                      child: Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          shape: BoxShape.circle,
                          border: Border.all(color: AppColors.border, width: 0.8),
                        ),
                        child: const Icon(Icons.arrow_forward_rounded, color: AppColors.textPrimary, size: 18),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            stepTitle,
                            style: const TextStyle(
                              color: AppColors.textPrimary,
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 1),
                          Text(
                            _step > 0 && _step < 3
                                ? '$_modeLabel · خطوة ${_step + 1} من 4 · دور $_currentPlayerName'
                                : '$_modeLabel · خطوة ${_step + 1} من 4',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: AppColors.textSecondary,
                              fontSize: 11,
                              fontWeight: FontWeight.w400,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              if (_step > 0)
                GestureDetector(
                  onTap: _resetFlow,
                  behavior: HitTestBehavior.opaque,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: AppColors.border, width: 0.8),
                    ),
                    child: const Text(
                      'إعادة من الأول',
                      style: TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 14),
          // 4-step progress line
          Row(
            children: List.generate(4, (i) {
              final isActive = i <= _step;
              return Expanded(
                child: Container(
                  height: 3,
                  margin: EdgeInsets.only(left: i < 3 ? 6 : 0),
                  decoration: BoxDecoration(
                    color: isActive ? _modePrimaryColor : AppColors.border.withValues(alpha: 0.4),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              );
            }),
          ),
        ],
      ),
    );
  }

  Widget _buildStepView() {
    switch (_step) {
      case 0:
        return _buildStep0Record();
      case 1:
        return _buildStep1ListenOnly();
      case 2:
        return _buildStep2RecordImitationOnly();
      case 3:
      default:
        return _buildStep3ResultAndSave();
    }
  }

  // --- STEP 0: RECORD ORIGINAL WITH PROMPT SUGGESTIONS & TIMER MODE TOGGLE ---
  Widget _buildStep0Record() {
    final timerText = '00:${_recordSeconds.toString().padLeft(2, '0')}';

    String step0ModeDescription;
    switch (widget.gameMode) {
      case 'timer':
        step0ModeDescription = 'اللاعب 1: سجّل جملتك.. واللاعب 2 هيكون معاه 7 ثوانٍ بس عشان يقلدها!';
        break;
      case 'party':
        step0ModeDescription = 'سجّل أول جملة للتحدي.. وكل أصحابك في الشلّة هيسمعوها ويحاولوا يقلدوها!';
        break;
      case 'effects':
        step0ModeDescription = 'سجّل جملتك.. وهنقلبها طلاسم مع مؤثرات الروبوت والصدى الصوتي!';
        break;
      case 'classic':
      default:
        step0ModeDescription = 'اللاعب 1: قول كلمة أو جملة بصوتك.. وهنعكسها لطلاسم لصاحبك بدون وقت!';
        break;
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
      child: Column(
        children: [
          const SizedBox(height: 10),
          Text(
            _isRecording ? timerText : 'تسجيل الصوت الأول',
            style: TextStyle(
              color: _isRecording ? AppColors.recordRed : AppColors.textPrimary,
              fontSize: 22,
              fontWeight: FontWeight.w600,
              letterSpacing: -0.3,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            step0ModeDescription,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AppColors.textSecondary,
              fontSize: 13,
              height: 1.45,
            ),
          ),
          const SizedBox(height: 16),

          // Feature 1: Prompt Suggestion Card
          if (_showPromptBox && _activePrompt != null)
            Container(
              padding: const EdgeInsets.all(16),
              margin: const EdgeInsets.only(bottom: 16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.border, width: 0.8),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x04000000),
                    blurRadius: 8,
                    offset: Offset(0, 2),
                  ),
                ],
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
                          color: AppColors.bgLight,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: AppColors.border, width: 0.8),
                        ),
                        child: Text(
                          _activePrompt!.category,
                          style: const TextStyle(
                            color: AppColors.textSecondary,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                      Row(
                        children: [
                          GestureDetector(
                            onTap: _cyclePrompt,
                            behavior: HitTestBehavior.opaque,
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(
                                color: AppColors.bgLight,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: const Row(
                                children: [
                                  Icon(Icons.refresh_rounded, size: 14, color: AppColors.textPrimary),
                                  SizedBox(width: 4),
                                  Text(
                                    'جملة تانية',
                                    style: TextStyle(
                                      color: AppColors.textPrimary,
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          GestureDetector(
                            onTap: _togglePromptBox,
                            behavior: HitTestBehavior.opaque,
                            child: const Padding(
                              padding: EdgeInsets.all(4),
                              child: Icon(Icons.close_rounded, size: 16, color: AppColors.textMuted),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    '«${_activePrompt!.text}»',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: AppColors.textPrimary,
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    _activePrompt!.tip,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 11.5,
                    ),
                  ),
                ],
              ),
            )
          else
            GestureDetector(
              onTap: _togglePromptBox,
              behavior: HitTestBehavior.opaque,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                margin: const EdgeInsets.only(bottom: 16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.border, width: 0.8),
                ),
                child: const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.lightbulb_outline_rounded, size: 17, color: AppColors.textPrimary),
                    SizedBox(width: 8),
                    Text(
                      'مش لاقي جملة؟ اضغط هنا لاقتراح تحدي',
                      style: TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
            ),

          // Feature 2: Timer Mode Selector
          Container(
            padding: const EdgeInsets.all(12),
            margin: const EdgeInsets.only(bottom: 24),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.border, width: 0.8),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(Icons.timer_outlined, size: 16, color: AppColors.textSecondary),
                    SizedBox(width: 6),
                    Text(
                      'مهلة تسجيل التقليد (تحدي الوقت):',
                      style: TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    _buildTimerOption(0, 'وقت حر (بدون وقت)'),
                    const SizedBox(width: 8),
                    _buildTimerOption(7, 'سريع (7 ثوانٍ)'),
                    const SizedBox(width: 8),
                    _buildTimerOption(5, 'خاطف (5 ثوانٍ)'),
                  ],
                ),
              ],
            ),
          ),

          // Calm pulsating record button
          GestureDetector(
            onTap: _onOriginalRecordTap,
            behavior: HitTestBehavior.opaque,
            child: AnimatedBuilder(
              animation: _recordPulseController,
              builder: (context, child) {
                final scale = _isRecording ? (1.0 + 0.04 * _recordPulseController.value) : 1.0;
                return Transform.scale(
                  scale: scale,
                  child: child,
                );
              },
              child: Container(
                width: 88,
                height: 88,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white,
                  border: Border.all(
                    color: _isRecording ? AppColors.recordRed : AppColors.border,
                    width: 1.5,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: _isRecording ? AppColors.recordRed.withValues(alpha: 0.12) : const Color(0x0A000000),
                      blurRadius: _isRecording ? 16 : 10,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Center(
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    width: _isRecording ? 26 : 58,
                    height: _isRecording ? 26 : 58,
                    decoration: BoxDecoration(
                      color: AppColors.recordRed,
                      borderRadius: BorderRadius.circular(_isRecording ? 6 : 29),
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            _isRecording ? 'اضغط لإيقاف التسجيل وعكس الصوت' : 'اضغط للتسجيل',
            style: TextStyle(
              color: _isRecording ? AppColors.recordRed : AppColors.textSecondary,
              fontSize: 13,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 20),
        ],
      ),
    );
  }

  Widget _buildTimerOption(int seconds, String label) {
    final isSelected = _timerDuration == seconds;
    return Expanded(
      child: GestureDetector(
        onTap: () {
          HapticFeedback.selectionClick();
          setState(() => _timerDuration = seconds);
        },
        behavior: HitTestBehavior.opaque,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
            color: isSelected ? _modePrimaryColor : AppColors.bgLight,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: isSelected ? _modePrimaryColor : AppColors.border,
              width: 0.8,
            ),
          ),
          child: Center(
            child: Text(
              label,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: isSelected ? Colors.white : AppColors.textSecondary,
                fontSize: 11,
                fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
              ),
            ),
          ),
        ),
      ),
    );
  }

  // --- STEP 1: LISTEN ONLY (WITH VOICE EFFECTS & WAVEFORM) ---
  Widget _buildStep1ListenOnly() {
    final isPlaying = _activeAudioPath != null && _activeAudioPath != 'loading';

    String step1ModeDescription;
    switch (widget.gameMode) {
      case 'timer':
        step1ModeDescription = 'اسمع الطلاسم واستعد.. أول ما تدوس جاهز هيكون معاك 7 ثوانٍ بس للتقليد!';
        break;
      case 'party':
        step1ModeDescription = 'دور: $_currentPlayerName · اسمع الطلاسم ودرّب لسانك عشان تجيب أعلى سكور في الشلّة!';
        break;
      case 'effects':
        step1ModeDescription = 'شغل الطلاسم مع المؤثرات الصوتية.. درّب لسانك على نفس النبرة الغريبة!';
        break;
      case 'classic':
      default:
        step1ModeDescription = 'اللاعب 2: شغل الصوت كذا مرة ودرّب لسانك على نفس النغمة والطلاسم براحتك!';
        break;
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Player Turn Badge
          Center(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.border, width: 0.8),
              ),
              child: Text(
                'دور: $_currentPlayerName',
                style: const TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          const Text(
            'اسمع الطلاسم المعكوسة',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: AppColors.textPrimary,
              fontSize: 22,
              fontWeight: FontWeight.w600,
              letterSpacing: -0.3,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            step1ModeDescription,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AppColors.textSecondary,
              fontSize: 13,
              height: 1.45,
            ),
          ),
          const SizedBox(height: 18),

          // Audio Player Card with Live Waveform
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: AppColors.border, width: 0.8),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x06000000),
                  blurRadius: 16,
                  offset: Offset(0, 4),
                ),
              ],
            ),
            child: Column(
              children: [
                GestureDetector(
                  onTap: _togglePlayReversed,
                  behavior: HitTestBehavior.opaque,
                  child: Container(
                    width: 68,
                    height: 68,
                    decoration: BoxDecoration(
                      color: _modePrimaryColor,
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: _modePrimaryColor.withAlpha(80),
                          blurRadius: 18,
                          offset: const Offset(0, 6),
                        ),
                      ],
                    ),
                    child: Center(
                      child: isPlaying
                          ? const MiniEqualizerIcon(
                              isPlaying: true,
                              color: Colors.white,
                              size: 28,
                            )
                          : const Icon(
                              Icons.play_arrow_rounded,
                              color: Colors.white,
                              size: 36,
                            ),
                    ),
                  ),
                ),
                const SizedBox(height: 16),

                // Interactive Minimalist Waveform
                MinimalistWaveform(
                  isPlaying: isPlaying,
                  height: 38,
                  barCount: 26,
                  color: _modePrimaryColor,
                  showLiveBadge: true,
                  liveLabel: 'جارِ تشغيل الطلاسم الآن',
                ),
                const SizedBox(height: 12),

                Text(
                  isPlaying ? 'جارِ تشغيل الطلاسم...' : 'اضغط للاستماع للطلاسم',
                  style: const TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 16),

                // Speed toggle
                GestureDetector(
                  onTap: _toggleSpeed,
                  behavior: HitTestBehavior.opaque,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                    decoration: BoxDecoration(
                      color: AppColors.bgLight,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: AppColors.border, width: 0.8),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.speed_rounded, size: 16, color: AppColors.textSecondary),
                        const SizedBox(width: 6),
                        Text(
                          'سرعة الصوت: ${_playbackSpeed}x ${_playbackSpeed == 0.7 ? '(بطيء للحفظ)' : '(عادي)'}',
                          style: const TextStyle(
                            color: AppColors.textSecondary,
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Feature 3: Voice Effects Selector
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.border, width: 0.8),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(Icons.graphic_eq_rounded, size: 16, color: AppColors.textSecondary),
                    SizedBox(width: 6),
                    Text(
                      'مؤثرات ونبرة صوت الطلاسم:',
                      style: TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: VoiceEffectType.values.map((eff) {
                    final isSelected = _selectedVoiceEffect == eff;
                    return GestureDetector(
                      onTap: () => _playReversedAudioWithEffect(eff),
                      behavior: HitTestBehavior.opaque,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        decoration: BoxDecoration(
                          color: isSelected ? _modePrimaryColor : AppColors.bgLight,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: isSelected ? _modePrimaryColor : AppColors.border,
                            width: 0.8,
                          ),
                        ),
                        child: Text(
                          eff.label,
                          style: TextStyle(
                            color: isSelected ? Colors.white : AppColors.textPrimary,
                            fontSize: 11.5,
                            fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),

          // CTA: Go to Imitation Recording
          GestureDetector(
            onTap: _goToImitationStep,
            behavior: HitTestBehavior.opaque,
            child: Container(
              height: 52,
              decoration: BoxDecoration(
                color: _modePrimaryColor,
                borderRadius: BorderRadius.circular(26),
                boxShadow: [
                  BoxShadow(
                    color: _modeDarkColor.withAlpha(100),
                    blurRadius: 12,
                    offset: const Offset(0, 5),
                  ),
                ],
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    'جاهز، ابدأ دور $_currentPlayerName',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 14.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(width: 8),
                  const Icon(Icons.arrow_back_rounded, color: Colors.white, size: 18),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),

          // Secondary: Re-record original
          Center(
            child: GestureDetector(
              onTap: _goBackToOriginal,
              behavior: HitTestBehavior.opaque,
              child: const Padding(
                padding: EdgeInsets.symmetric(vertical: 6, horizontal: 12),
                child: Text(
                  'إعادة تسجيل الجملة الأصلية (اللاعب 1)',
                  style: TextStyle(
                    color: AppColors.textMuted,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
        ],
      ),
    );
  }

  // --- STEP 2: RECORD IMITATION ONLY WITH TIMER MODE ---
  Widget _buildStep2RecordImitationOnly() {
    final timerText = '00:${_recordSeconds.toString().padLeft(2, '0')}';
    final isPlayingReversed = _activeAudioPath == _reversedAudioPath;

    String step2ModeDescription;
    switch (widget.gameMode) {
      case 'timer':
        step2ModeDescription = 'معاك 7 ثوانٍ بس! العداد التنازلي شغال والتكتكة هتبدأ قبل النهاية!';
        break;
      case 'party':
        step2ModeDescription = 'دور: $_currentPlayerName · قول نفس الطلاسم واكسب المركز الأول في الشلّة!';
        break;
      case 'effects':
        step2ModeDescription = 'قلّد نفس نبرة الطلاسم الفضائية اللي سمعتها.. وهنعكسها ونحسب سكورك!';
        break;
      case 'classic':
      default:
        step2ModeDescription = 'اللاعب 2: قول نفس الأصوات والطلاسم اللي حفظتها براحتك بدون استعجال!';
        break;
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Player Turn Badge
          Center(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.border, width: 0.8),
              ),
              child: Text(
                'دور: $_currentPlayerName',
                style: const TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            _isRecording ? timerText : 'سجّل تقليد الطلاسم',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: _isRecording ? AppColors.recordRed : AppColors.textPrimary,
              fontSize: 22,
              fontWeight: FontWeight.w600,
              letterSpacing: -0.3,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            step2ModeDescription,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AppColors.textSecondary,
              fontSize: 13,
              height: 1.45,
            ),
          ),
          const SizedBox(height: 16),

          // Feature 2: Timer Mode Badge (if enabled)
          if (_timerDuration > 0)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              margin: const EdgeInsets.only(bottom: 16),
              decoration: BoxDecoration(
                color: _isRecording && _timerRemaining <= 3
                    ? AppColors.recordRed.withValues(alpha: 0.08)
                    : Colors.white,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: _isRecording && _timerRemaining <= 3 ? AppColors.recordRed : AppColors.border,
                  width: 0.8,
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.timer_rounded,
                    size: 16,
                    color: _isRecording && _timerRemaining <= 3 ? AppColors.recordRed : AppColors.textSecondary,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    _isRecording
                        ? 'متبقي: $_timerRemaining ثوانٍ!'
                        : 'مهلة التسجيل المحددة: $_timerDuration ثوانٍ',
                    style: TextStyle(
                      color: _isRecording && _timerRemaining <= 3 ? AppColors.recordRed : AppColors.textPrimary,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),

          // Quick Refresher Bar
          Center(
            child: GestureDetector(
              onTap: _togglePlayReversed,
              behavior: HitTestBehavior.opaque,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: AppColors.border, width: 0.8),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      isPlayingReversed ? Icons.pause_rounded : Icons.play_arrow_rounded,
                      size: 18,
                      color: AppColors.textPrimary,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      isPlayingReversed ? 'إيقاف الطلاسم' : 'سماع الطلاسم للتذكرة',
                      style: const TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),

          const SizedBox(height: 36),

          // Imitation Record Button with calm pulse
          Center(
            child: Column(
              children: [
                GestureDetector(
                  onTap: _onImitationRecordTap,
                  behavior: HitTestBehavior.opaque,
                  child: AnimatedBuilder(
                    animation: _recordPulseController,
                    builder: (context, child) {
                      final scale = _isRecording ? (1.0 + 0.04 * _recordPulseController.value) : 1.0;
                      return Transform.scale(
                        scale: scale,
                        child: child,
                      );
                    },
                    child: Container(
                      width: 88,
                      height: 88,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: Colors.white,
                        border: Border.all(
                          color: _isRecording ? AppColors.recordRed : AppColors.border,
                          width: 1.5,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: _isRecording ? AppColors.recordRed.withValues(alpha: 0.12) : const Color(0x0A000000),
                            blurRadius: _isRecording ? 16 : 10,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: Center(
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 180),
                          width: _isRecording ? 26 : 58,
                          height: _isRecording ? 26 : 58,
                          decoration: BoxDecoration(
                            color: AppColors.recordRed,
                            borderRadius: BorderRadius.circular(_isRecording ? 6 : 29),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                Text(
                  _isRecording ? 'اضغط لإيقاف التسجيل وكشف النتيجة' : 'اضغط وسجّل تقليدك',
                  style: TextStyle(
                    color: _isRecording ? AppColors.recordRed : AppColors.textSecondary,
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 36),

          // Return to listening
          Center(
            child: GestureDetector(
              onTap: _goBackToListen,
              behavior: HitTestBehavior.opaque,
              child: const Padding(
                padding: EdgeInsets.symmetric(vertical: 6, horizontal: 12),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.arrow_forward_rounded, size: 14, color: AppColors.textSecondary),
                    SizedBox(width: 6),
                    Text(
                      'الرجوع لصفحة الاستماع',
                      style: TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
        ],
      ),
    );
  }

  // --- STEP 3: RESULT, MULTIPLAYER LEADERBOARD & ARCHIVE ---
  Widget _buildStep3ResultAndSave() {
    final score = _score;
    final pct = score?.percentage ?? 80;
    final isPlayingOrig = _activeAudioPath == _originalAudioPath;
    final isPlayingRecon = _activeAudioPath == _reconstructedAudioPath;

    String evaluationText;
    if (pct >= 85) {
      evaluationText = 'أسطورة! رجعتها شبه الأصلية بالظبط';
    } else if (pct >= 60) {
      evaluationText = 'قريب جداً! بس فيها شوية طلاسم مضحكة';
    } else {
      evaluationText = 'طلاسم فضائية ملهاش أي علاقة بالواقع!';
    }

    final sortedAttempts = List<PlayerAttempt>.from(_attempts)
      ..sort((a, b) => b.score.compareTo(a.score));

    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Player Result Badge
          Center(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.border, width: 0.8),
              ),
              child: Text(
                'نتيجة: $_currentPlayerName',
                style: const TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),

          // Arcade Score Showcase Card
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 22),
            decoration: BoxDecoration(
              gradient: pct >= 85
                  ? const LinearGradient(
                      colors: [Color(0xFFFFFBEB), Color(0xFFFEF3C7)],
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                    )
                  : LinearGradient(
                      colors: [Colors.white, _modePrimaryColor.withOpacity(0.08)],
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                    ),
              borderRadius: BorderRadius.circular(24),
              border: Border.all(
                color: pct >= 85 ? const Color(0xFFF59E0B) : _modePrimaryColor.withOpacity(0.4),
                width: 2,
              ),
              boxShadow: [
                BoxShadow(
                  color: (pct >= 85 ? const Color(0xFFD97706) : _modeDarkColor).withOpacity(0.25),
                  offset: const Offset(0, 4),
                  blurRadius: 0,
                ),
                BoxShadow(
                  color: Colors.black.withOpacity(0.04),
                  blurRadius: 12,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Column(
              children: [
                Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    gradient: pct >= 85
                        ? const LinearGradient(
                            colors: [Color(0xFFFBBF24), Color(0xFFF59E0B)],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          )
                        : LinearGradient(
                            colors: [_modePrimaryColor, _modeDarkColor],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: (pct >= 85 ? const Color(0xFFB45309) : _modeDarkColor).withOpacity(0.4),
                        offset: const Offset(0, 3),
                        blurRadius: 0,
                      ),
                    ],
                  ),
                  child: Icon(
                    pct >= 85
                        ? Icons.emoji_events_rounded
                        : (pct >= 65 ? Icons.star_rounded : Icons.sports_esports_rounded),
                    color: Colors.white,
                    size: 28,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  '$pct%',
                  style: TextStyle(
                    color: pct >= 85 ? const Color(0xFF78350F) : _modePrimaryColor,
                    fontSize: 58,
                    fontWeight: FontWeight.w900,
                    letterSpacing: -1.5,
                  ),
                ),
                Text(
                  'نسبة التطابق للأصل',
                  style: TextStyle(
                    color: pct >= 85 ? const Color(0xFF92400E) : AppColors.textSecondary,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                  decoration: BoxDecoration(
                    color: pct >= 85
                        ? const Color(0xFFFDE68A)
                        : _modePrimaryColor.withOpacity(0.12),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: pct >= 85 ? const Color(0xFFF59E0B) : _modePrimaryColor.withOpacity(0.3),
                      width: 1,
                    ),
                  ),
                  child: Text(
                    evaluationText,
                    style: TextStyle(
                      color: pct >= 85 ? const Color(0xFF78350F) : _modeDarkColor,
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 20),

          // Comparison row 1: Original
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
            decoration: BoxDecoration(
              color: isPlayingOrig ? _modePrimaryColor.withOpacity(0.06) : Colors.white,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: isPlayingOrig ? _modePrimaryColor : AppColors.border,
                width: isPlayingOrig ? 1.6 : 1.0,
              ),
              boxShadow: [
                BoxShadow(
                  color: (isPlayingOrig ? _modePrimaryColor : AppColors.border).withOpacity(0.12),
                  offset: const Offset(0, 3),
                  blurRadius: 0,
                ),
              ],
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'الصوت الأصلي',
                      style: TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 14.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    SizedBox(height: 2),
                    Text(
                      'الجملة الأولى قبل ما تتعكس',
                      style: TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
                GestureDetector(
                  onTap: _togglePlayOriginal,
                  behavior: HitTestBehavior.opaque,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                    decoration: BoxDecoration(
                      color: _modePrimaryColor,
                      borderRadius: BorderRadius.circular(16),
                      boxShadow: [
                        BoxShadow(
                          color: _modeDarkColor,
                          offset: const Offset(0, 3),
                          blurRadius: 0,
                        ),
                      ],
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        MiniEqualizerIcon(
                          isPlaying: isPlayingOrig,
                          size: 14,
                          color: Colors.white,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          isPlayingOrig ? 'إيقاف' : 'اسمع الأصلي',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),

          // Comparison row 2: Current Player's Reconstructed Attempt
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
            decoration: BoxDecoration(
              color: isPlayingRecon ? _modePrimaryColor.withOpacity(0.06) : Colors.white,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: isPlayingRecon ? _modePrimaryColor : AppColors.border,
                width: isPlayingRecon ? 1.6 : 1.0,
              ),
              boxShadow: [
                BoxShadow(
                  color: (isPlayingRecon ? _modePrimaryColor : AppColors.border).withOpacity(0.12),
                  offset: const Offset(0, 3),
                  blurRadius: 0,
                ),
              ],
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'تقليد $_currentPlayerName لما اتعكس',
                      style: const TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 14.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 2),
                    const Text(
                      'اسمع هل رجعت لأصلها ولا لأ؟',
                      style: TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
                GestureDetector(
                  onTap: () => _togglePlayReconstructed(),
                  behavior: HitTestBehavior.opaque,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                    decoration: BoxDecoration(
                      color: _modePrimaryColor,
                      borderRadius: BorderRadius.circular(16),
                      boxShadow: [
                        BoxShadow(
                          color: _modeDarkColor,
                          offset: const Offset(0, 3),
                          blurRadius: 0,
                        ),
                      ],
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        MiniEqualizerIcon(
                          isPlaying: isPlayingRecon,
                          size: 14,
                          color: Colors.white,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          isPlayingRecon ? 'إيقاف' : 'اسمع التقليد',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),

          // Feature 5: Multiplayer Leaderboard Card (if multiple players)
          if (sortedAttempts.length > 1) ...[
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.border, width: 0.8),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'ترتيب صدارة الشلّة في الجولة',
                        style: TextStyle(
                          color: AppColors.textPrimary,
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: AppColors.bgLight,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          '${sortedAttempts.length} لاعبين',
                          style: const TextStyle(
                            color: AppColors.textSecondary,
                            fontSize: 11,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  ...sortedAttempts.asMap().entries.map((entry) {
                    final rank = entry.key + 1;
                    final att = entry.value;
                    final isThisActive = _activeAudioPath == att.reconstructedPath;

                    return Container(
                      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 10),
                      margin: const EdgeInsets.only(bottom: 6),
                      decoration: BoxDecoration(
                        color: AppColors.bgLight,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(
                            children: [
                              Text(
                                '$rank.',
                                style: const TextStyle(
                                  color: AppColors.textPrimary,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                att.playerName,
                                style: const TextStyle(
                                  color: AppColors.textPrimary,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                          Row(
                            children: [
                              Text(
                                '${att.score}%',
                                style: const TextStyle(
                                  color: AppColors.textPrimary,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(width: 10),
                              GestureDetector(
                                onTap: () => _togglePlayReconstructed(att.reconstructedPath),
                                behavior: HitTestBehavior.opaque,
                                child: Container(
                                  padding: const EdgeInsets.all(4),
                                  decoration: BoxDecoration(
                                    color: _modePrimaryColor,
                                    shape: BoxShape.circle,
                                  ),
                                  child: Icon(
                                    isThisActive ? Icons.pause_rounded : Icons.play_arrow_rounded,
                                    color: Colors.white,
                                    size: 16,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    );
                  }),
                ],
              ),
            ),
            const SizedBox(height: 16),
          ],

          // Action 1: Add New Player to Same Round (Pass & Play)
          GestureDetector(
            onTap: _promptNewPlayerTurn,
            behavior: HitTestBehavior.opaque,
            child: Container(
              height: 50,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: _modePrimaryColor, width: 1.8),
                boxShadow: [
                  BoxShadow(
                    color: _modePrimaryColor.withOpacity(0.18),
                    offset: const Offset(0, 3),
                    blurRadius: 0,
                  ),
                ],
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.person_add_rounded, size: 20, color: _modePrimaryColor),
                  const SizedBox(width: 8),
                  Text(
                    'تحدي لاعب جديد في نفس الجولة',
                    style: TextStyle(
                      color: _modePrimaryColor,
                      fontSize: 14.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),

          // Action 2: Save to Archive button
          GestureDetector(
            onTap: _saveToArchive,
            behavior: HitTestBehavior.opaque,
            child: Container(
              height: 50,
              decoration: BoxDecoration(
                color: _isSaved ? AppColors.bgLight : _modePrimaryColor,
                borderRadius: BorderRadius.circular(20),
                border: _isSaved ? Border.all(color: AppColors.border, width: 1.2) : null,
                boxShadow: _isSaved
                    ? null
                    : [
                        BoxShadow(
                          color: _modeDarkColor,
                          offset: const Offset(0, 4),
                          blurRadius: 0,
                        ),
                      ],
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    _isSaved ? Icons.check_circle_rounded : Icons.save_alt_rounded,
                    size: 20,
                    color: _isSaved ? AppColors.textSecondary : Colors.white,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    _isSaved ? 'تم الحفظ في الأرشيف' : 'حفظ الجولة في الأرشيف',
                    style: TextStyle(
                      color: _isSaved ? AppColors.textSecondary : Colors.white,
                      fontSize: 14.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),

          // Action 3: Retry imitation for current player
          GestureDetector(
            onTap: _retryImitation,
            behavior: HitTestBehavior.opaque,
            child: Container(
              height: 50,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: AppColors.border, width: 1.5),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x14000000),
                    offset: Offset(0, 3),
                    blurRadius: 0,
                  ),
                ],
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.refresh_rounded, size: 20, color: AppColors.textPrimary),
                  const SizedBox(width: 8),
                  Text(
                    'حاول تقلّد تاني يا $_currentPlayerName',
                    style: const TextStyle(
                      color: AppColors.textPrimary,
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),

          // Action 4: New Round from scratch
          GestureDetector(
            onTap: _resetFlow,
            behavior: HitTestBehavior.opaque,
            child: Container(
              height: 48,
              decoration: BoxDecoration(
                color: AppColors.bgLight,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: AppColors.border.withOpacity(0.6), width: 1),
              ),
              child: const Center(
                child: Text(
                  'جولة جديدة تماماً',
                  style: TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),
        ],
      ),
    );
  }
}
