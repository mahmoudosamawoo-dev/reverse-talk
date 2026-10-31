import 'dart:async';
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

class PartyChallengeScreen extends StatefulWidget {
  final SavedChallenge? initialChallenge;

  const PartyChallengeScreen({
    super.key,
    this.initialChallenge,
  });

  @override
  State<PartyChallengeScreen> createState() => _PartyChallengeScreenState();
}

class _PartyChallengeScreenState extends State<PartyChallengeScreen> {
  final AudioManager _audio = AudioManager();

  // Steps:
  // 0: إعداد لاعبي الشلّة واختيار التصنيف
  // 1: تسجيل الحكم لجملة التحدي
  // 2: دوران التحدي بين المتسابقين (استماع + تقليد + سكور فوري)
  // 3: منصة التتويج والليدربورد النهائي للشلّة
  int _step = 0;

  // Players Roster
  final List<String> _players = ['أحمد', 'سارة', 'كريم'];
  final TextEditingController _newPlayerController = TextEditingController();

  // Prompt & Audio
  ChallengePrompt? _activePrompt;
  String? _originalAudioPath;
  String? _reversedAudioPath;

  // Host Step 1 Recording
  bool _isHostRecording = false;
  int _hostRecordSeconds = 0;
  Timer? _hostTimer;

  // 3-2-1 Countdown State
  bool _showCountdown = false;
  VoidCallback? _onCountdownDone;

  // Step 2 Turn-based state
  int _currentTurnIndex = 0;
  // Sub-phases of turn: 0: Pass phone interstitial, 1: Listen, 2: Record imitation, 3: Turn score
  int _turnPhase = 0;

  bool _isListeningReversed = false;
  bool _isTurnRecording = false;
  int _turnRecordSeconds = 0;
  Timer? _turnRecordTimer;
  String? _currentTurnReconPath;
  int? _currentTurnScore;

  final List<PlayerAttempt> _attempts = [];

  // Playback & Processing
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
      _attempts.addAll(ch.attempts);
      _activePrompt = ChallengePrompt(text: ch.aiText, category: 'تحدي محفوظ', tip: '');
      _isSaved = true;
    } else {
      _activePrompt = PromptService.getRandomPrompt();
    }
    _playerSub = _audio.onPlayerStateChanged.listen((state) {
      if (state == PlayerState.completed || state == PlayerState.stopped) {
        if (mounted) {
          setState(() {
            _isListeningReversed = false;
            _activeAudioPlaying = null;
          });
        }
      }
    });
  }

  @override
  void dispose() {
    _hostTimer?.cancel();
    _turnRecordTimer?.cancel();
    _playerSub?.cancel();
    _newPlayerController.dispose();
    _audio.stop();
    super.dispose();
  }

  void _addPlayer() {
    final name = _newPlayerController.text.trim();
    if (name.isNotEmpty && !_players.contains(name)) {
      HapticFeedback.selectionClick();
      setState(() {
        _players.add(name);
        _newPlayerController.clear();
      });
    }
  }

  void _removePlayer(int index) {
    if (_players.length > 2) {
      HapticFeedback.selectionClick();
      setState(() => _players.removeAt(index));
    }
  }

  // --- STEP 1: HOST RECORDS ---
  void _onHostRecordPressed() {
    if (_isHostRecording) {
      _stopHostRecording();
    } else {
      HapticFeedback.selectionClick();
      setState(() {
        _showCountdown = true;
        _onCountdownDone = () {
          setState(() => _showCountdown = false);
          _startHostRecording();
        };
      });
    }
  }

  Future<void> _startHostRecording() async {
    final hasPerm = await _audio.hasPermission();
    if (!hasPerm) return;
    final path = await _audio.startRecording('party_host');
    setState(() {
      _isHostRecording = true;
      _hostRecordSeconds = 0;
      _originalAudioPath = path;
    });
    _hostTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (mounted) {
        setState(() => _hostRecordSeconds++);
        if (_hostRecordSeconds >= 10) _stopHostRecording();
      }
    });
  }

  Future<void> _stopHostRecording() async {
    HapticFeedback.mediumImpact();
    _hostTimer?.cancel();
    final path = await _audio.stopRecording();
    if (path != null && mounted) {
      setState(() {
        _isHostRecording = false;
        _originalAudioPath = path;
        _isProcessing = true;
      });

      final revPath = await _audio.reverseAudio(path, 'party_target');
      if (mounted) {
        setState(() {
          _reversedAudioPath = revPath;
          _isProcessing = false;
          _step = 2;
          _currentTurnIndex = 0;
          _turnPhase = 0; // Show pass phone interstitial
        });
      }
    }
  }

  // --- STEP 2: TURN-BASED ACTIONS ---
  Future<void> _togglePlayReversed() async {
    if (_reversedAudioPath == null) return;
    HapticFeedback.selectionClick();
    if (_isListeningReversed) {
      await _audio.stop();
      setState(() => _isListeningReversed = false);
    } else {
      setState(() => _isListeningReversed = true);
      await _audio.playFile(_reversedAudioPath!);
    }
  }

  void _onTurnRecordPressed() {
    if (_isTurnRecording) {
      _stopTurnRecording();
    } else {
      HapticFeedback.selectionClick();
      setState(() {
        _showCountdown = true;
        _onCountdownDone = () {
          setState(() => _showCountdown = false);
          _startTurnRecording();
        };
      });
    }
  }

  Future<void> _startTurnRecording() async {
    final hasPerm = await _audio.hasPermission();
    if (!hasPerm) return;
    final path = await _audio.startRecording('party_imitation');
    setState(() {
      _isTurnRecording = true;
      _turnRecordSeconds = 0;
    });
    _turnRecordTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (mounted) {
        setState(() => _turnRecordSeconds++);
        if (_turnRecordSeconds >= 10) _stopTurnRecording();
      }
    });
  }

  Future<void> _stopTurnRecording() async {
    HapticFeedback.mediumImpact();
    _turnRecordTimer?.cancel();
    final path = await _audio.stopRecording();
    if (path != null && mounted) {
      setState(() {
        _isTurnRecording = false;
        _isProcessing = true;
      });

      final reconPath = await _audio.reverseAudio(path, 'party_recon_${_players[_currentTurnIndex]}');

      int score = 75;
      if (_originalAudioPath != null) {
        final res = await ScoringService.calculateScore(
          originalPath: _originalAudioPath!,
          reconstructedPath: reconPath,
        );
        score = res.percentage;
      }

      final attempt = PlayerAttempt(
        playerName: _players[_currentTurnIndex],
        imitationPath: path,
        reconstructedPath: reconPath,
        score: score,
      );

      if (mounted) {
        setState(() {
          _currentTurnReconPath = reconPath;
          _currentTurnScore = score;
          _attempts.add(attempt);
          _isProcessing = false;
          _turnPhase = 3; // Show turn score
        });
        _audio.playChime();
      }
    }
  }

  void _nextTurnOrFinish() {
    HapticFeedback.selectionClick();
    _audio.stop();
    if (_currentTurnIndex < _players.length - 1) {
      // Next player
      setState(() {
        _currentTurnIndex++;
        _turnPhase = 0; // pass phone interstitial
        _currentTurnReconPath = null;
        _currentTurnScore = null;
      });
    } else {
      // All finished -> Podium!
      setState(() {
        _step = 3;
      });
    }
  }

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

  Future<void> _savePartyChallenge() async {
    if (_isSaved || _originalAudioPath == null || _reversedAudioPath == null || _attempts.isEmpty) return;
    HapticFeedback.selectionClick();

    final now = DateTime.now();
    final formattedDate = '${now.day}/${now.month}/${now.year}';
    final formattedTime = '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';

    // Best score from party
    int topScore = 0;
    for (final a in _attempts) {
      if (a.score > topScore) topScore = a.score;
    }

    final challenge = SavedChallenge(
      id: now.millisecondsSinceEpoch.toString(),
      title: 'تحدي الشلّة $formattedTime',
      date: formattedDate,
      originalPath: _originalAudioPath!,
      reversedPath: _reversedAudioPath!,
      reconstructedPath: _attempts.first.reconstructedPath,
      score: topScore,
      aiText: _activePrompt?.text ?? 'تحدي جماعي',
      attempts: _attempts,
      mode: 'party',
    );

    await StorageService.saveChallenge(challenge);
    setState(() => _isSaved = true);
  }

  void _resetFlow() {
    HapticFeedback.lightImpact();
    _hostTimer?.cancel();
    _turnRecordTimer?.cancel();
    _audio.stop();
    setState(() {
      _step = 0;
      _originalAudioPath = null;
      _reversedAudioPath = null;
      _attempts.clear();
      _currentTurnIndex = 0;
      _turnPhase = 0;
      _isHostRecording = false;
      _isTurnRecording = false;
      _currentTurnReconPath = null;
      _currentTurnScore = null;
      _isProcessing = false;
      _isSaved = false;
      _activeAudioPlaying = null;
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
                        'تحدي الشلّة والقعدة',
                        style: TextStyle(
                          color: AppColors.textPrimary,
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        'متعدد اللاعبين · ${_players.length} لاعبين',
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
                      color: const Color(0xFFF1F5F9),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Text(
                      'خطوة ${_step + 1} من 4',
                      style: const TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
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
                        color: isActive ? AppColors.partyPrimary : AppColors.border,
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
                          CircularProgressIndicator(strokeWidth: 2, color: AppColors.partyPrimary),
                          SizedBox(height: 16),
                          Text(
                            'جاري حساب سكور الشلّة ومقارنة الصوت...',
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
              title: 'استعد لتسجيل دور الشلّة!',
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
        return _buildStep0RosterSetup();
      case 1:
        return _buildStep1HostRecording();
      case 2:
        return _buildStep2TurnLoop();
      case 3:
      default:
        return _buildStep3PartyPodium();
    }
  }

  // --- STEP 0: ROSTER SETUP ---
  Widget _buildStep0RosterSetup() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Mode Banner - Arcade Party Style
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: AppColors.partyPrimary.withOpacity(0.3), width: 1.5),
            boxShadow: [
              BoxShadow(
                color: AppColors.partyPrimary.withOpacity(0.12),
                offset: const Offset(0, 3),
                blurRadius: 0,
              ),
            ],
          ),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  gradient: AppColors.partyGradient,
                  borderRadius: BorderRadius.circular(12),
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.partyDark.withOpacity(0.4),
                      offset: const Offset(0, 2),
                      blurRadius: 0,
                    ),
                  ],
                ),
                child: const Icon(Icons.groups_rounded, size: 24, color: Colors.white),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'مود القعدة والضحك',
                      style: TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      'كلمة واحدة من صاحب الدور.. وكل أصحابك في القعدة ينافسوا على الليدربورد!',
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
        const SizedBox(height: 18),

        // Players List Card - Arcade Roster
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: AppColors.partyPrimary.withOpacity(0.3), width: 1.5),
            boxShadow: [
              BoxShadow(
                color: AppColors.partyPrimary.withOpacity(0.12),
                offset: const Offset(0, 4),
                blurRadius: 0,
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'مين هيلعب في القعدة؟',
                    style: TextStyle(
                      color: AppColors.textPrimary,
                      fontSize: 14.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: AppColors.partyPrimary.withOpacity(0.12),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      '${_players.length} لاعبين',
                      style: const TextStyle(
                        color: AppColors.partyDark,
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),

              // Player Chips - Tactile Party Badges
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: _players.asMap().entries.map((entry) {
                  final idx = entry.key;
                  final name = entry.value;
                  return Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(
                      color: AppColors.partyPrimary.withOpacity(0.08),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: AppColors.partyPrimary.withOpacity(0.35), width: 1.2),
                      boxShadow: [
                        BoxShadow(
                          color: AppColors.partyPrimary.withOpacity(0.1),
                          offset: const Offset(0, 2),
                          blurRadius: 0,
                        ),
                      ],
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 20,
                          height: 20,
                          decoration: const BoxDecoration(
                            color: AppColors.partyPrimary,
                            shape: BoxShape.circle,
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            '${idx + 1}',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          name,
                          style: const TextStyle(
                            color: AppColors.textPrimary,
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        if (_players.length > 2) ...[
                          const SizedBox(width: 8),
                          GestureDetector(
                            onTap: () => _removePlayer(idx),
                            child: Container(
                              padding: const EdgeInsets.all(2),
                              decoration: BoxDecoration(
                                color: AppColors.partyPrimary.withOpacity(0.15),
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(Icons.close_rounded, size: 12, color: AppColors.partyDark),
                            ),
                          ),
                        ],
                      ],
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 18),

              // Add player field
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _newPlayerController,
                      decoration: InputDecoration(
                        hintText: 'اسم لاعب جديد...',
                        hintStyle: const TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
                        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                        filled: true,
                        fillColor: AppColors.bgLight,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide(color: AppColors.partyPrimary.withOpacity(0.2), width: 1),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide(color: AppColors.partyPrimary.withOpacity(0.2), width: 1),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: const BorderSide(color: AppColors.partyPrimary, width: 1.5),
                        ),
                      ),
                      onSubmitted: (_) => _addPlayer(),
                    ),
                  ),
                  const SizedBox(width: 10),
                  GestureDetector(
                    onTap: _addPlayer,
                    behavior: HitTestBehavior.opaque,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
                      decoration: BoxDecoration(
                        gradient: AppColors.partyGradient,
                        borderRadius: BorderRadius.circular(14),
                        boxShadow: [
                          BoxShadow(
                            color: AppColors.partyDark.withOpacity(0.4),
                            offset: const Offset(0, 3),
                            blurRadius: 0,
                          ),
                        ],
                      ),
                      child: const Row(
                        children: [
                          Icon(Icons.add_rounded, size: 18, color: Colors.white),
                          SizedBox(width: 4),
                          Text(
                            'إضافة',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 28),

        // Proceed Button - Tactile 3D
        GestureDetector(
          onTap: () {
            HapticFeedback.selectionClick();
            setState(() => _step = 1);
          },
          behavior: HitTestBehavior.opaque,
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 16),
            decoration: BoxDecoration(
              gradient: AppColors.partyGradient,
              borderRadius: BorderRadius.circular(18),
              boxShadow: [
                BoxShadow(
                  color: AppColors.partyDark.withOpacity(0.6),
                  offset: const Offset(0, 4),
                  blurRadius: 0,
                ),
              ],
            ),
            alignment: Alignment.center,
            child: const Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.play_arrow_rounded, color: Colors.white, size: 22),
                SizedBox(width: 8),
                Text(
                  'تأكيد الشلّة وبدء دور الحكم',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 15,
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

  // --- STEP 1: HOST RECORDING ---
  Widget _buildStep1HostRecording() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Role Tag
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: const Color(0xFFF8FAFC),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.border, width: 0.8),
          ),
          child: Column(
            children: const [
              Text(
                'دور الحكم (صاحب الكلمة الأولى)',
                style: TextStyle(color: AppColors.textPrimary, fontSize: 13, fontWeight: FontWeight.w700),
              ),
              SizedBox(height: 4),
              Text(
                'سجّل كلمة التحدي.. وكل لاعبي الشلّة هيسمعوا طلاسمها المعكوسة وينافسوا على السكور!',
                textAlign: TextAlign.center,
                style: TextStyle(color: AppColors.textSecondary, fontSize: 11),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),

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
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      _activePrompt!.category,
                      style: const TextStyle(color: AppColors.textSecondary, fontSize: 11, fontWeight: FontWeight.w600),
                    ),
                    GestureDetector(
                      onTap: () {
                        HapticFeedback.selectionClick();
                        setState(() => _activePrompt = PromptService.getRandomPrompt(_activePrompt?.text));
                      },
                      child: const Text(
                        'اقتراح آخر',
                        style: TextStyle(color: AppColors.partyPrimary, fontSize: 11.5, fontWeight: FontWeight.w600),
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
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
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
                onTap: _onHostRecordPressed,
                child: Container(
                  width: 84,
                  height: 84,
                  decoration: BoxDecoration(
                    color: _isHostRecording ? Colors.red.shade600 : AppColors.partyPrimary,
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: (_isHostRecording ? Colors.red : AppColors.partyPrimary).withAlpha(60),
                        blurRadius: 18,
                        spreadRadius: 2,
                      ),
                    ],
                  ),
                  child: Icon(
                    _isHostRecording ? Icons.stop_rounded : Icons.mic_none_rounded,
                    color: Colors.white,
                    size: 38,
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Text(
                _isHostRecording
                    ? 'جاري التسجيل.. ($_hostRecordSeconds ثانية) - اضغط للإيقاف'
                    : 'اضغط وسجّل كلمة التحدي للشلّة',
                style: TextStyle(
                  color: _isHostRecording ? Colors.red.shade700 : AppColors.textPrimary,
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

  // --- STEP 2: TURN LOOP ---
  Widget _buildStep2TurnLoop() {
    final playerName = _players[_currentTurnIndex];

    if (_turnPhase == 0) {
      // Interstitial: Pass phone - Arcade Party Style
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 28),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [Colors.white, AppColors.partyLight.withOpacity(0.08)],
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
              ),
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: AppColors.partyPrimary.withOpacity(0.35), width: 1.8),
              boxShadow: [
                BoxShadow(
                  color: AppColors.partyDark.withOpacity(0.18),
                  offset: const Offset(0, 5),
                  blurRadius: 0,
                ),
                BoxShadow(
                  color: Colors.black.withOpacity(0.04),
                  blurRadius: 12,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: Column(
              children: [
                Container(
                  width: 68,
                  height: 68,
                  decoration: BoxDecoration(
                    gradient: AppColors.partyGradient,
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.partyDark.withOpacity(0.4),
                        offset: const Offset(0, 4),
                        blurRadius: 0,
                      ),
                    ],
                  ),
                  child: const Icon(Icons.phone_android_rounded, size: 34, color: Colors.white),
                ),
                const SizedBox(height: 20),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
                  decoration: BoxDecoration(
                    color: AppColors.partyPrimary.withOpacity(0.12),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.partyPrimary.withOpacity(0.3), width: 1),
                  ),
                  child: Text(
                    'المتسابق رقم ${_currentTurnIndex + 1} من أصل ${_players.length}',
                    style: const TextStyle(
                      color: AppColors.partyDark,
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'سلّم التليفون لـ «$playerName»',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 22,
                    fontWeight: FontWeight.w900,
                    letterSpacing: -0.3,
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'استعد لسماع الطلاسم المعكوسة عشان تقلدها بأعلى دقة!',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 24),
                GestureDetector(
                  onTap: () {
                    HapticFeedback.selectionClick();
                    setState(() => _turnPhase = 1); // Go to listen
                  },
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    decoration: BoxDecoration(
                      gradient: AppColors.partyGradient,
                      borderRadius: BorderRadius.circular(18),
                      boxShadow: [
                        BoxShadow(
                          color: AppColors.partyDark.withOpacity(0.6),
                          offset: const Offset(0, 4),
                          blurRadius: 0,
                        ),
                      ],
                    ),
                    alignment: Alignment.center,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.play_arrow_rounded, color: Colors.white, size: 22),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            'أنا $playerName وجاهز أسمع الطلاسم!',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 15,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      );
    }

    if (_turnPhase == 1) {
      // Listen to Gibberish
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'دور: $playerName',
            style: const TextStyle(
              color: AppColors.textPrimary,
              fontSize: 16,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 12),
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
                  'اسمع طلاسم التحدي كويس عشان تقلدها',
                  style: TextStyle(color: AppColors.textSecondary, fontSize: 12),
                ),
                const SizedBox(height: 18),
                MinimalistWaveform(
                  isPlaying: _isListeningReversed,
                  barCount: 28,
                  color: AppColors.partyPrimary,
                  height: 48,
                  showLiveBadge: true,
                  liveLabel: 'جاري تشغيل الطلاسم للشلّة',
                ),
                const SizedBox(height: 18),
                GestureDetector(
                  onTap: _togglePlayReversed,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                    decoration: BoxDecoration(
                      color: AppColors.partyPrimary,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        MiniEqualizerIcon(
                          isPlaying: _isListeningReversed,
                          color: Colors.white,
                          size: 16,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          _isListeningReversed ? 'إيقاف' : 'تشغيل الطلاسم',
                          style: const TextStyle(color: Colors.white, fontSize: 12.5, fontWeight: FontWeight.w600),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 28),
          ElevatedButton(
            onPressed: () {
              HapticFeedback.selectionClick();
              _audio.stop();
              setState(() {
                _isListeningReversed = false;
                _turnPhase = 2; // Go to record imitation
              });
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.partyPrimary,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            ),
            child: const Text('فهمت الطلاسم! ابدأ التسجيل', style: TextStyle(fontWeight: FontWeight.w700)),
          ),
        ],
      );
    }

    if (_turnPhase == 2) {
      // Record imitation
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'تسجيل تقليد: $playerName',
            style: const TextStyle(
              color: AppColors.textPrimary,
              fontSize: 16,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'قلّد نبرة وحروف الطلاسم اللي سمعتها بالضبط',
            style: TextStyle(color: AppColors.textSecondary, fontSize: 12),
          ),
          const SizedBox(height: 40),
          Center(
            child: Column(
              children: [
                GestureDetector(
                  onTap: _onTurnRecordPressed,
                  child: Container(
                    width: 84,
                    height: 84,
                    decoration: BoxDecoration(
                      color: _isTurnRecording ? Colors.red.shade600 : AppColors.partyPrimary,
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: (_isTurnRecording ? Colors.red : AppColors.partyPrimary).withAlpha(60),
                          blurRadius: 18,
                          spreadRadius: 2,
                        ),
                      ],
                    ),
                    child: Icon(
                      _isTurnRecording ? Icons.stop_rounded : Icons.mic_none_rounded,
                      color: Colors.white,
                      size: 38,
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  _isTurnRecording
                      ? 'جاري التسجيل.. ($_turnRecordSeconds ثانية) - اضغط للإيقاف'
                  : 'اضغط وسجّل تقليدك للطلاسم',
                  style: TextStyle(
                    color: _isTurnRecording ? Colors.red.shade700 : AppColors.textPrimary,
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

    // _turnPhase == 3: Turn score revealed
    final isLastPlayer = _currentTurnIndex >= _players.length - 1;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: AppColors.border, width: 0.8),
          ),
          child: Column(
            children: [
              Text(
                'سكور المتسابق: $playerName',
                style: const TextStyle(color: AppColors.textSecondary, fontSize: 13, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 8),
              Text(
                '$_currentTurnScore%',
                style: const TextStyle(
                  color: AppColors.partyPrimary,
                  fontSize: 50,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -1,
                ),
              ),
              const SizedBox(height: 16),
              if (_currentTurnReconPath != null)
                GestureDetector(
                  onTap: () => _playTrack(_currentTurnReconPath!),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    decoration: BoxDecoration(
                      color: _activeAudioPlaying == _currentTurnReconPath ? AppColors.partyPrimary : const Color(0xFFF1F5F9),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          _activeAudioPlaying == _currentTurnReconPath ? Icons.pause_rounded : Icons.play_arrow_rounded,
                          size: 16,
                          color: _activeAudioPlaying == _currentTurnReconPath ? Colors.white : AppColors.textPrimary,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          'استمع لتقليد $playerName (بعد العكس)',
                          style: TextStyle(
                            color: _activeAudioPlaying == _currentTurnReconPath ? Colors.white : AppColors.textPrimary,
                            fontSize: 12,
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
        const SizedBox(height: 28),
        ElevatedButton(
          onPressed: _nextTurnOrFinish,
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.partyPrimary,
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(vertical: 14),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          ),
          child: Text(
            isLastPlayer
                ? 'عرض منصة التتويج وليدربورد الشلّة!'
                : 'التالي: دور ${_players[_currentTurnIndex + 1]} ->',
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
          ),
        ),
      ],
    );
  }

  // --- STEP 3: PODIUM & LEADERBOARD ---
  Widget _buildStep3PartyPodium() {
    // Sort attempts by score descending
    final sortedAttempts = List<PlayerAttempt>.from(_attempts)
      ..sort((a, b) => b.score.compareTo(a.score));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Trophy Header - Golden Arcade Style
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFFFFFBEB), Color(0xFFFEF3C7)],
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
            ),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: const Color(0xFFF59E0B), width: 2),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFFD97706).withOpacity(0.35),
                offset: const Offset(0, 5),
                blurRadius: 0,
              ),
              BoxShadow(
                color: Colors.black.withOpacity(0.04),
                blurRadius: 12,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: Column(
            children: [
              Container(
                width: 60,
                height: 60,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFFFBBF24), Color(0xFFF59E0B)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFFB45309).withOpacity(0.4),
                      offset: const Offset(0, 3),
                      blurRadius: 0,
                    ),
                  ],
                ),
                child: const Icon(Icons.emoji_events_rounded, color: Colors.white, size: 32),
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 5),
                decoration: BoxDecoration(
                  color: const Color(0xFFFDE68A),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: const Color(0xFFF59E0B), width: 1.2),
                ),
                child: const Text(
                  'بطل القعدة والجولة',
                  style: TextStyle(
                    color: Color(0xFF78350F),
                    fontSize: 13,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              if (sortedAttempts.isNotEmpty) ...[
                Text(
                  sortedAttempts.first.playerName,
                  style: const TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 28,
                    fontWeight: FontWeight.w900,
                    letterSpacing: -0.5,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'حقق ${sortedAttempts.first.score}% دقة تطابق أسطورية!',
                  style: const TextStyle(
                    color: Color(0xFF92400E),
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 18),

        // Secret Revealed
        if (_activePrompt != null)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.partyPrimary.withOpacity(0.3), width: 1.2),
              boxShadow: [
                BoxShadow(
                  color: AppColors.partyPrimary.withOpacity(0.08),
                  offset: const Offset(0, 3),
                  blurRadius: 0,
                ),
              ],
            ),
            child: Column(
              children: [
                const Text(
                  'الجملة التي تنافست عليها الشلّة:',
                  style: TextStyle(color: AppColors.textSecondary, fontSize: 11.5, fontWeight: FontWeight.w500),
                ),
                const SizedBox(height: 6),
                Text(
                  '«${_activePrompt!.text}»',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),
        const SizedBox(height: 18),

        // Leaderboard List
        const Text(
          'ليدربورد القعدة (اضغط لسماع أي محاولة):',
          style: TextStyle(
            color: AppColors.textPrimary,
            fontSize: 14,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 10),

        ...sortedAttempts.asMap().entries.map((entry) {
          final rank = entry.key + 1;
          final item = entry.value;
          final isPlayingThis = _activeAudioPlaying == item.reconstructedPath;

          Color badgeColor;
          Color badgeTextColor = Colors.white;
          if (rank == 1) {
            badgeColor = const Color(0xFFF59E0B);
          } else if (rank == 2) {
            badgeColor = const Color(0xFF64748B);
          } else if (rank == 3) {
            badgeColor = const Color(0xFFB45309);
          } else {
            badgeColor = const Color(0xFFE2E8F0);
            badgeTextColor = AppColors.textSecondary;
          }

          return Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: isPlayingThis ? AppColors.partyPrimary.withOpacity(0.08) : Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: isPlayingThis
                    ? AppColors.partyPrimary
                    : (rank == 1 ? const Color(0xFFF59E0B) : AppColors.border),
                width: isPlayingThis || rank == 1 ? 1.6 : 1.0,
              ),
              boxShadow: [
                BoxShadow(
                  color: (rank == 1 ? const Color(0xFFF59E0B) : AppColors.border).withOpacity(0.12),
                  offset: const Offset(0, 3),
                  blurRadius: 0,
                ),
              ],
            ),
            child: Row(
              children: [
                Container(
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(
                    color: badgeColor,
                    shape: BoxShape.circle,
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    '$rank',
                    style: TextStyle(
                      color: badgeTextColor,
                      fontSize: 13,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    item.playerName,
                    style: TextStyle(
                      color: isPlayingThis ? AppColors.partyPrimary : AppColors.textPrimary,
                      fontSize: 14.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: AppColors.partyPrimary.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    '${item.score}%',
                    style: const TextStyle(
                      color: AppColors.partyPrimary,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                GestureDetector(
                  onTap: () => _playTrack(item.reconstructedPath),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: isPlayingThis ? AppColors.partyPrimary : AppColors.bgLight,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: isPlayingThis ? AppColors.partyPrimary : AppColors.border,
                        width: 1,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        MiniEqualizerIcon(
                          isPlaying: isPlayingThis,
                          size: 14,
                          color: isPlayingThis ? Colors.white : AppColors.textPrimary,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          isPlayingThis ? 'إيقاف' : 'اسمع',
                          style: TextStyle(
                            color: isPlayingThis ? Colors.white : AppColors.textPrimary,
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
        }),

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
                    'جولة جديدة للشلّة',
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
                onTap: _isSaved ? null : _savePartyChallenge,
                behavior: HitTestBehavior.opaque,
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  decoration: BoxDecoration(
                    gradient: _isSaved
                        ? null
                        : AppColors.partyGradient,
                    color: _isSaved ? Colors.green.shade600 : null,
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: [
                      BoxShadow(
                        color: (_isSaved ? Colors.green.shade800 : AppColors.partyDark).withOpacity(0.6),
                        offset: const Offset(0, 3),
                        blurRadius: 0,
                      ),
                    ],
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    _isSaved ? 'تم الحفظ في الأرشيف' : 'حفظ نتائج القعدة',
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
}
