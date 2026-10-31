import 'dart:async';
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

class VoiceLabScreen extends StatefulWidget {
  final int initialStep;
  final SavedChallenge? initialChallenge;

  const VoiceLabScreen({
    super.key,
    this.initialStep = 0,
    this.initialChallenge,
  });

  @override
  State<VoiceLabScreen> createState() => _VoiceLabScreenState();
}

class _VoiceLabScreenState extends State<VoiceLabScreen> {
  final AudioManager _audio = AudioManager();

  // Steps:
  // 0: تسجيل العينة الصوتية في المختبر
  // 1: لوحة تحكم الطلاسم الفضائية والمؤثرات الحية (Alien FX Deck)
  // 2: تحدي تقليد الكائن الفضائي
  // 3: مختبر النتيجة والتحول الفضائي
  int _step = 0;

  // Selected Effect & Speed
  VoiceEffectType _selectedEffect = VoiceEffectType.robot;
  double _playbackSpeed = 1.0;

  ChallengePrompt? _activePrompt;

  // File paths
  String? _originalAudioPath;
  String? _reversedAudioPath;
  String? _effectAudioPath;
  String? _reconstructedAudioPath;

  final Map<VoiceEffectType, String> _effectAudioCache = {};

  // Step 0 recording
  bool _isStep0Recording = false;
  int _step0Seconds = 0;
  Timer? _step0Timer;

  // Step 1 preview
  bool _isPlayingFx = false;

  // Step 2 imitation
  bool _isListeningChallenge = false;
  bool _isImitationRecording = false;
  int _imitationSeconds = 0;
  Timer? _imitationTimer;

  // 3-2-1 Countdown State
  bool _showCountdown = false;
  VoidCallback? _onCountdownDone;

  // Step 3 results
  ScoreResult? _score;
  bool _isProcessing = false;
  bool _isSaved = false;
  String? _activeAudioPlaying;
  StreamSubscription<PlayerState>? _playerSub;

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
    }
    _playerSub = _audio.onPlayerStateChanged.listen((state) {
      if (state == PlayerState.completed || state == PlayerState.stopped) {
        if (mounted) {
          setState(() {
            _isPlayingFx = false;
            _isListeningChallenge = false;
            _activeAudioPlaying = null;
          });
        }
      }
    });
  }

  @override
  void dispose() {
    _step0Timer?.cancel();
    _imitationTimer?.cancel();
    _playerSub?.cancel();
    _audio.stop();
    super.dispose();
  }

  // --- STEP 0: RECORD BASE AUDIO ---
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
    final path = await _audio.startRecording('voicelab_orig');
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

      // Generate clean reversed audio
      final revPath = await _audio.reverseAudio(path, 'voicelab_clean');
      _effectAudioCache.clear();
      _effectAudioCache[VoiceEffectType.normal] = revPath;

      // Pre-generate robot effect
      final robotPath = await AudioEffectsService.getAudioWithEffect(
        inputPath: revPath,
        effect: VoiceEffectType.robot,
        outputKey: 'voicelab_robot',
      );
      _effectAudioCache[VoiceEffectType.robot] = robotPath;

      if (mounted) {
        setState(() {
          _reversedAudioPath = revPath;
          _effectAudioPath = robotPath;
          _isProcessing = false;
          _step = 1; // Go to Alien FX Deck
        });
      }
    }
  }

  // --- STEP 1: ALIEN FX DECK ---
  Future<void> _selectEffect(VoiceEffectType effect) async {
    HapticFeedback.selectionClick();
    _audio.stop();
    setState(() {
      _selectedEffect = effect;
      _isPlayingFx = false;
    });

    if (!_effectAudioCache.containsKey(effect) && _reversedAudioPath != null) {
      setState(() => _isProcessing = true);
      final path = await AudioEffectsService.getAudioWithEffect(
        inputPath: _reversedAudioPath!,
        effect: effect,
        outputKey: 'voicelab_${effect.name}',
      );
      if (mounted) {
        setState(() {
          _effectAudioCache[effect] = path;
          _effectAudioPath = path;
          _isProcessing = false;
        });
      }
    } else {
      setState(() {
        _effectAudioPath = _effectAudioCache[effect];
      });
    }
  }

  Future<void> _togglePlayFx() async {
    final path = _effectAudioPath ?? _reversedAudioPath;
    if (path == null) return;
    HapticFeedback.selectionClick();

    if (_isPlayingFx) {
      await _audio.stop();
      setState(() => _isPlayingFx = false);
    } else {
      setState(() => _isPlayingFx = true);
      final rate = _selectedEffect.playbackRate * _playbackSpeed;
      await _audio.playFile(path, speed: rate);
    }
  }

  void _confirmEffectAndProceed() {
    HapticFeedback.heavyImpact();
    _audio.stop();
    setState(() {
      _isPlayingFx = false;
      _step = 2; // Go to Alien imitation challenge
    });
  }

  // --- STEP 2: ALIEN IMITATION CHALLENGE ---
  Future<void> _togglePlayChallengeAudio() async {
    final path = _effectAudioPath ?? _reversedAudioPath;
    if (path == null) return;
    HapticFeedback.selectionClick();

    if (_isListeningChallenge) {
      await _audio.stop();
      setState(() => _isListeningChallenge = false);
    } else {
      setState(() => _isListeningChallenge = true);
      final rate = _selectedEffect.playbackRate * _playbackSpeed;
      await _audio.playFile(path, speed: rate);
    }
  }

  void _onImitationRecordPressed() {
    if (_isImitationRecording) {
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
    if (!hasPerm) return;
    final path = await _audio.startRecording('voicelab_imitation');
    setState(() {
      _isImitationRecording = true;
      _imitationSeconds = 0;
    });
    _imitationTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (mounted) {
        setState(() => _imitationSeconds++);
        if (_imitationSeconds >= 10) _stopImitationRecording();
      }
    });
  }

  Future<void> _stopImitationRecording() async {
    HapticFeedback.mediumImpact();
    _imitationTimer?.cancel();
    final path = await _audio.stopRecording();
    if (path != null && mounted) {
      setState(() {
        _isImitationRecording = false;
        _isProcessing = true;
      });

      // Reverse Player 2's imitation
      final reconPath = await _audio.reverseAudio(path, 'voicelab_recon');

      ScoreResult scoreRes;
      if (_originalAudioPath != null) {
        scoreRes = await ScoringService.calculateScore(
          originalPath: _originalAudioPath!,
          reconstructedPath: reconPath,
        );
      } else {
        scoreRes = const ScoreResult(percentage: 80, title: 'ممتاز', comment: '', emoji: '', isWin: true);
      }

      if (mounted) {
        setState(() {
          _reconstructedAudioPath = reconPath;
          _score = scoreRes;
          _isProcessing = false;
          _step = 3;
        });
        _audio.playChime();
      }
    }
  }

  // --- STEP 3: RESULTS & PLAYBACK ---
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

  Future<void> _saveLabChallenge() async {
    if (_isSaved || _originalAudioPath == null || _reversedAudioPath == null || _reconstructedAudioPath == null) return;
    HapticFeedback.selectionClick();

    final now = DateTime.now();
    final formattedDate = '${now.day}/${now.month}/${now.year}';
    final formattedTime = '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';

    final challenge = SavedChallenge(
      id: now.millisecondsSinceEpoch.toString(),
      title: 'طلاسم ${_selectedEffect.label} $formattedTime',
      date: formattedDate,
      originalPath: _originalAudioPath!,
      reversedPath: _effectAudioPath ?? _reversedAudioPath!,
      reconstructedPath: _reconstructedAudioPath!,
      score: _score?.percentage ?? 80,
      aiText: _activePrompt?.text ?? 'مختبر المؤثرات',
      mode: 'effects',
    );

    await StorageService.saveChallenge(challenge);
    setState(() => _isSaved = true);
  }

  void _resetFlow() {
    HapticFeedback.lightImpact();
    _step0Timer?.cancel();
    _imitationTimer?.cancel();
    _audio.stop();
    setState(() {
      _step = 0;
      _originalAudioPath = null;
      _reversedAudioPath = null;
      _effectAudioPath = null;
      _reconstructedAudioPath = null;
      _score = null;
      _isStep0Recording = false;
      _isPlayingFx = false;
      _isListeningChallenge = false;
      _isImitationRecording = false;
      _isProcessing = false;
      _isSaved = false;
      _activeAudioPlaying = null;
      _selectedEffect = VoiceEffectType.robot;
      _playbackSpeed = 1.0;
      _effectAudioCache.clear();
      _activePrompt = PromptService.getRandomPrompt();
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
                        'مختبر الطلاسم الفضائية',
                        style: TextStyle(
                          color: AppColors.textPrimary,
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        'مؤثرات ونبرات صوتية · خطوة ${_step + 1} من 4',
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
                      color: AppColors.effectsPrimary,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Text(
                      _selectedEffect.label,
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
                        color: isActive ? AppColors.effectsPrimary : AppColors.border,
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
                          CircularProgressIndicator(strokeWidth: 2, color: AppColors.effectsPrimary),
                          SizedBox(height: 16),
                          Text(
                            'جاري توليد المؤثر الصوتي وتحويل الترددات...',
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
              title: 'استعد لمختبر الصوت!',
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
        return _buildStep0RecordSample();
      case 1:
        return _buildStep1AlienFxDeck();
      case 2:
        return _buildStep2ImitationChallenge();
      case 3:
      default:
        return _buildStep3Results();
    }
  }

  // --- STEP 0: RECORD BASE SAMPLE ---
  Widget _buildStep0RecordSample() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Mode Banner - Cosmic Arcade
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: AppColors.effectsPrimary.withOpacity(0.25), width: 1.5),
            boxShadow: [
              BoxShadow(
                color: AppColors.effectsPrimary.withOpacity(0.12),
                offset: const Offset(0, 3),
                blurRadius: 0,
              ),
            ],
          ),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  gradient: AppColors.effectsGradient,
                  borderRadius: BorderRadius.circular(12),
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.effectsDark.withOpacity(0.35),
                      offset: const Offset(0, 2),
                      blurRadius: 0,
                    ),
                  ],
                ),
                child: const Icon(Icons.graphic_eq_rounded, size: 22, color: Colors.white),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'مختبر النبرات الفضائية',
                      style: TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      'سجل أي جملة أو صوت.. وحوّله في الخطوة التالية لروبوت، عملاق، أو صدى فضائي!',
                      style: TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // Prompt Card
        if (_activePrompt != null)
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: AppColors.effectsPrimary.withOpacity(0.25), width: 1.5),
              boxShadow: [
                BoxShadow(
                  color: AppColors.effectsPrimary.withOpacity(0.1),
                  offset: const Offset(0, 3),
                  blurRadius: 0,
                ),
              ],
            ),
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: AppColors.effectsPrimary.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        _activePrompt!.category,
                        style: const TextStyle(
                          color: AppColors.effectsDark,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    GestureDetector(
                      onTap: () {
                        HapticFeedback.selectionClick();
                        setState(() => _activePrompt = PromptService.getRandomPrompt(_activePrompt?.text));
                      },
                      child: const Row(
                        children: [
                          Icon(Icons.refresh_rounded, size: 14, color: AppColors.effectsPrimary),
                          SizedBox(width: 4),
                          Text(
                            'جملة أخرى',
                            style: TextStyle(
                              color: AppColors.effectsPrimary,
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Text(
                  '«${_activePrompt!.text}»',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
                    letterSpacing: -0.3,
                  ),
                ),
              ],
            ),
          ),
        const SizedBox(height: 36),

        // Record Button - Tactile 3D Arcade
        Center(
          child: Column(
            children: [
              GestureDetector(
                onTap: _onStep0RecordPressed,
                child: Container(
                  width: 92,
                  height: 92,
                  decoration: BoxDecoration(
                    gradient: _isStep0Recording
                        ? const LinearGradient(colors: [Color(0xFFEF4444), Color(0xFFDC2626)])
                        : AppColors.effectsGradient,
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: _isStep0Recording
                            ? const Color(0xFF991B1B)
                            : AppColors.effectsDark,
                        offset: const Offset(0, 5),
                        blurRadius: 0,
                      ),
                      BoxShadow(
                        color: (_isStep0Recording ? Colors.red : AppColors.effectsPrimary).withOpacity(0.3),
                        blurRadius: 18,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Icon(
                    _isStep0Recording ? Icons.stop_rounded : Icons.mic_none_rounded,
                    color: Colors.white,
                    size: 42,
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                _isStep0Recording
                    ? 'جاري التسجيل.. ($_step0Seconds ثانية) - اضغط للإيقاف'
                    : 'اضغط وسجّل عينة الصوت للمختبر',
                style: TextStyle(
                  color: _isStep0Recording ? Colors.red.shade700 : AppColors.textPrimary,
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // --- STEP 1: ALIEN FX DECK ---
  Widget _buildStep1AlienFxDeck() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Waveform Visualizer
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: AppColors.border, width: 0.8),
          ),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'المعاينة الصوتية الحية',
                    style: TextStyle(color: AppColors.textPrimary, fontSize: 13.5, fontWeight: FontWeight.w700),
                  ),
                  Text(
                    '${_selectedEffect.label} (${_playbackSpeed}x)',
                    style: const TextStyle(color: AppColors.textSecondary, fontSize: 11.5, fontWeight: FontWeight.w600),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              MinimalistWaveform(
                isPlaying: _isPlayingFx,
                barCount: 28,
                color: AppColors.effectsPrimary,
                height: 48,
                showLiveBadge: true,
                liveLabel: 'جاري تشغيل الطلاسم الفضائية',
              ),
              const SizedBox(height: 16),
              GestureDetector(
                onTap: _togglePlayFx,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 10),
                  decoration: BoxDecoration(
                    color: AppColors.effectsPrimary,
                    borderRadius: BorderRadius.circular(22),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      MiniEqualizerIcon(
                        isPlaying: _isPlayingFx,
                        color: Colors.white,
                        size: 16,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        _isPlayingFx ? 'إيقاف المعاينة' : 'استمع للمؤثر الآن',
                        style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w600),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),

        // FX Soundboard Selector
        const Text(
          'اختر المؤثر الفضائي:',
          style: TextStyle(color: AppColors.textPrimary, fontSize: 13, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 10),

        Row(
          children: [
            _buildFxChip(VoiceEffectType.robot, 'روبوت فضائي', Icons.smart_toy_outlined),
            const SizedBox(width: 8),
            _buildFxChip(VoiceEffectType.deep, 'كائن عملاق', Icons.record_voice_over_outlined),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            _buildFxChip(VoiceEffectType.chipmunk, 'كائن مجري', Icons.bolt_outlined),
            const SizedBox(width: 8),
            _buildFxChip(VoiceEffectType.echo, 'صدى كوزمك', Icons.surround_sound_outlined),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            _buildFxChip(VoiceEffectType.normal, 'عكس نقي (بدون فلتر)', Icons.swap_horiz_rounded),
          ],
        ),

        const SizedBox(height: 20),

        // Speed Dial Selector
        const Text(
          'سرعة التردد:',
          style: TextStyle(color: AppColors.textPrimary, fontSize: 13, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 10),
        Row(
          children: [0.75, 1.0, 1.25, 1.5].map((speed) {
            final isSel = _playbackSpeed == speed;
            return Expanded(
              child: GestureDetector(
                onTap: () {
                  HapticFeedback.selectionClick();
                  _audio.stop();
                  setState(() {
                    _playbackSpeed = speed;
                    _isPlayingFx = false;
                  });
                },
                child: Container(
                  margin: const EdgeInsets.symmetric(horizontal: 4),
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  decoration: BoxDecoration(
                    gradient: isSel ? AppColors.effectsGradient : null,
                    color: isSel ? null : Colors.white,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: isSel ? AppColors.effectsPrimary : AppColors.border,
                      width: isSel ? 1.5 : 1,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: (isSel ? AppColors.effectsDark : AppColors.border).withOpacity(isSel ? 0.4 : 0.15),
                        offset: const Offset(0, 3),
                        blurRadius: 0,
                      ),
                    ],
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    '${speed}x',
                    style: TextStyle(
                      color: isSel ? Colors.white : AppColors.textPrimary,
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
            );
          }).toList(),
        ),

        const SizedBox(height: 32),

        // Confirm Button - Tactile 3D
        GestureDetector(
          onTap: _confirmEffectAndProceed,
          behavior: HitTestBehavior.opaque,
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 16),
            decoration: BoxDecoration(
              gradient: AppColors.effectsGradient,
              borderRadius: BorderRadius.circular(18),
              boxShadow: [
                BoxShadow(
                  color: AppColors.effectsDark.withOpacity(0.6),
                  offset: const Offset(0, 4),
                  blurRadius: 0,
                ),
              ],
            ),
            alignment: Alignment.center,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.bolt_rounded, color: Colors.white, size: 20),
                const SizedBox(width: 8),
                Text(
                  'تثبيت طلاسم ${_selectedEffect.label} وتحدي التقليد',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 14.5,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildFxChip(VoiceEffectType effect, String label, IconData icon) {
    final isSelected = _selectedEffect == effect;
    return Expanded(
      child: GestureDetector(
        onTap: () => _selectEffect(effect),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          decoration: BoxDecoration(
            gradient: isSelected ? AppColors.effectsGradient : null,
            color: isSelected ? null : Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: isSelected ? AppColors.effectsPrimary : AppColors.effectsPrimary.withOpacity(0.2),
              width: isSelected ? 1.8 : 1.2,
            ),
            boxShadow: [
              BoxShadow(
                color: (isSelected ? AppColors.effectsDark : AppColors.border).withOpacity(isSelected ? 0.4 : 0.15),
                offset: const Offset(0, 3),
                blurRadius: 0,
              ),
            ],
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 18,
                color: isSelected ? Colors.white : AppColors.effectsPrimary,
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: isSelected ? Colors.white : AppColors.textPrimary,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // --- STEP 2: ALIEN IMITATION CHALLENGE ---
  Widget _buildStep2ImitationChallenge() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: AppColors.border, width: 0.8),
          ),
          child: Column(
            children: [
              const Text(
                'تحدي تقليد الكائن الفضائي',
                style: TextStyle(color: AppColors.textPrimary, fontSize: 14, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 6),
              Text(
                'اسمع طلاسم ${_selectedEffect.label} كويس وقلّد نبرتها المعكوسة بدقة!',
                textAlign: TextAlign.center,
                style: const TextStyle(color: AppColors.textSecondary, fontSize: 12),
              ),
              const SizedBox(height: 18),
              GestureDetector(
                onTap: _togglePlayChallengeAudio,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 10),
                  decoration: BoxDecoration(
                    color: AppColors.effectsPrimary,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      MiniEqualizerIcon(
                        isPlaying: _isListeningChallenge,
                        size: 16,
                        color: Colors.white,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        _isListeningChallenge ? 'إيقاف' : 'اسمع طلاسم ${_selectedEffect.label}',
                        style: const TextStyle(color: Colors.white, fontSize: 12.5, fontWeight: FontWeight.w600),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 36),

        // Imitation Record Button
        Center(
          child: Column(
            children: [
              GestureDetector(
                onTap: _onImitationRecordPressed,
                child: Container(
                  width: 84,
                  height: 84,
                  decoration: BoxDecoration(
                    color: _isImitationRecording ? Colors.red.shade600 : AppColors.effectsPrimary,
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: (_isImitationRecording ? Colors.red : AppColors.effectsPrimary).withAlpha(60),
                        blurRadius: 18,
                        spreadRadius: 2,
                      ),
                    ],
                  ),
                  child: Icon(
                    _isImitationRecording ? Icons.stop_rounded : Icons.mic_none_rounded,
                    color: Colors.white,
                    size: 38,
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Text(
                _isImitationRecording
                    ? 'جاري التسجيل.. ($_imitationSeconds ثانية) - اضغط للإيقاف'
                    : 'اضغط وسجّل تقليد طلاسم الكائن الفضائي',
                style: TextStyle(
                  color: _isImitationRecording ? Colors.red.shade700 : AppColors.textPrimary,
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

  // --- STEP 3: RESULTS ---
  Widget _buildStep3Results() {
    final score = _score?.percentage ?? 80;
    final rating = score >= 75 ? 'مخلوق فضائي أسطوري' : 'محاولة بشرية مجتهدة';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Score Card - Cosmic Arcade Style
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [Colors.white, AppColors.effectsLight.withOpacity(0.08)],
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
            ),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: AppColors.effectsPrimary.withOpacity(0.4), width: 1.8),
            boxShadow: [
              BoxShadow(
                color: AppColors.effectsDark.withOpacity(0.2),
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
                width: 54,
                height: 54,
                decoration: BoxDecoration(
                  gradient: AppColors.effectsGradient,
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.effectsDark.withOpacity(0.4),
                      offset: const Offset(0, 3),
                      blurRadius: 0,
                    ),
                  ],
                ),
                child: const Icon(Icons.auto_awesome_rounded, color: Colors.white, size: 28),
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
                decoration: BoxDecoration(
                  color: AppColors.effectsPrimary.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.effectsPrimary.withOpacity(0.3), width: 1),
                ),
                child: Text(
                  rating,
                  style: const TextStyle(
                    color: AppColors.effectsDark,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Text(
                '$score%',
                style: const TextStyle(
                  color: AppColors.effectsPrimary,
                  fontSize: 58,
                  fontWeight: FontWeight.w900,
                  letterSpacing: -1.5,
                ),
              ),
              const Text(
                'تطابق التردد الفضائي',
                style: TextStyle(color: AppColors.textSecondary, fontSize: 13, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                decoration: BoxDecoration(
                  color: AppColors.bgLight,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  'المؤثر المستخدم: ${_selectedEffect.label}',
                  style: const TextStyle(color: AppColors.textSecondary, fontSize: 11.5, fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),

        // Audio comparisons
        if (_originalAudioPath != null && _reconstructedAudioPath != null) ...[
          _buildAudioTile(
            title: 'الصوت الأصلي',
            path: _originalAudioPath!,
            isPlaying: _activeAudioPlaying == _originalAudioPath,
          ),
          const SizedBox(height: 10),
          _buildAudioTile(
            title: 'تقليدك الفضائي (بعد ما اتعكس)',
            path: _reconstructedAudioPath!,
            isPlaying: _activeAudioPlaying == _reconstructedAudioPath,
          ),
        ],

        const SizedBox(height: 24),

        // Actions - Tactile 3D Buttons
        Row(
          children: [
            Expanded(
              child: GestureDetector(
                onTap: _resetFlow,
                behavior: HitTestBehavior.opaque,
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppColors.border, width: 1.5),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x18000000),
                        offset: Offset(0, 3),
                        blurRadius: 0,
                      ),
                    ],
                  ),
                  alignment: Alignment.center,
                  child: const Text(
                    'تجربة مؤثر تاني',
                    style: TextStyle(
                      color: AppColors.textPrimary,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: GestureDetector(
                onTap: _isSaved ? null : _saveLabChallenge,
                behavior: HitTestBehavior.opaque,
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  decoration: BoxDecoration(
                    gradient: _isSaved ? null : AppColors.effectsGradient,
                    color: _isSaved ? Colors.green.shade600 : null,
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: [
                      BoxShadow(
                        color: (_isSaved ? Colors.green.shade800 : AppColors.effectsDark).withOpacity(0.6),
                        offset: const Offset(0, 3),
                        blurRadius: 0,
                      ),
                    ],
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    _isSaved ? 'تم الحفظ في الأرشيف' : 'حفظ طلاسم المختبر',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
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
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: isPlaying ? AppColors.effectsPrimary.withOpacity(0.08) : Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isPlaying ? AppColors.effectsPrimary : AppColors.border,
          width: isPlaying ? 1.5 : 1.0,
        ),
        boxShadow: [
          BoxShadow(
            color: (isPlaying ? AppColors.effectsPrimary : AppColors.border).withOpacity(0.12),
            offset: const Offset(0, 3),
            blurRadius: 0,
          ),
        ],
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              if (isPlaying) ...[
                const MiniEqualizerIcon(isPlaying: true, color: AppColors.effectsPrimary, size: 16),
                const SizedBox(width: 8),
              ],
              Text(
                title,
                style: TextStyle(
                  color: isPlaying ? AppColors.effectsPrimary : AppColors.textPrimary,
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          GestureDetector(
            onTap: () => _playTrack(path),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
              decoration: BoxDecoration(
                color: isPlaying ? AppColors.effectsPrimary : AppColors.bgLight,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: isPlaying ? AppColors.effectsPrimary : AppColors.border,
                  width: 1,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
                    size: 16,
                    color: isPlaying ? Colors.white : AppColors.textPrimary,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    isPlaying ? 'إيقاف' : 'استمع',
                    style: TextStyle(
                      color: isPlaying ? Colors.white : AppColors.textPrimary,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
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
