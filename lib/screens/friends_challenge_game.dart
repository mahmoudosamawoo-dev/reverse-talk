import 'dart:async';
import 'package:flutter/material.dart';
import 'package:record/record.dart';
import '../models/game_model.dart';
import '../services/audio_manager.dart';
import '../services/scoring_service.dart';
import '../widgets/audio_player_card.dart';
import '../widgets/record_button.dart';
import '../widgets/waveform_visualizer.dart';

class FriendsChallengeGame extends StatefulWidget {
  const FriendsChallengeGame({super.key});

  @override
  State<FriendsChallengeGame> createState() => _FriendsChallengeGameState();
}

class _FriendsChallengeGameState extends State<FriendsChallengeGame>
    with SingleTickerProviderStateMixin {
  final AudioManager _audio = AudioManager();

  // Game state
  GamePhase _phase = GamePhase.welcome;
  String _playerOneName = 'اللاعب الأول';
  String _playerTwoName = 'اللاعب الثاني';
  int _playerOneScore = 0;
  int _playerTwoScore = 0;
  int _currentRound = 1;

  // Prompts
  ChallengePrompt _suggestedPrompt = ChallengePrompts.getRandom();

  // Audio files
  String? _p1OriginalPath;
  String? _p1ReversedPath;
  String? _p2ImitationPath;
  String? _p2ReconstructedPath;

  // Recording status
  bool _isRecording = false;
  double? _currentAmplitude;
  StreamSubscription<Amplitude>? _ampSub;

  // Score
  ScoreResult? _scoreResult;

  // Controllers for player names
  late TextEditingController _p1Controller;
  late TextEditingController _p2Controller;

  @override
  void initState() {
    super.initState();
    _p1Controller = TextEditingController(text: _playerOneName);
    _p2Controller = TextEditingController(text: _playerTwoName);
  }

  void _startAmplitudeListener() {
    _ampSub?.cancel();
    _ampSub = _audio.onAmplitudeChanged.listen((amp) {
      if (mounted && _isRecording) {
        setState(() => _currentAmplitude = amp.current);
      }
    });
  }

  void _stopAmplitudeListener() {
    _ampSub?.cancel();
    _ampSub = null;
    _currentAmplitude = null;
  }

  @override
  void dispose() {
    _stopAmplitudeListener();
    _audio.stop();
    _p1Controller.dispose();
    _p2Controller.dispose();
    super.dispose();
  }

  void _nextRandomPrompt() {
    setState(() {
      _suggestedPrompt = ChallengePrompts.getRandom();
    });
  }

  Future<void> _startRecording(String key) async {
    final hasPerm = await _audio.hasPermission();
    if (!hasPerm) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('يرجى منح إذن المايكروفون للتسجيل')),
        );
      }
      return;
    }

    await _audio.startRecording(key);
    _startAmplitudeListener();
    setState(() => _isRecording = true);
  }

  Future<void> _stopP1Recording() async {
    _stopAmplitudeListener();
    final path = await _audio.stopRecording();
    setState(() {
      _isRecording = false;
      _phase = GamePhase.evaluating;
    });

    if (path != null) {
      _p1OriginalPath = path;
      // Reverse original audio
      final rev = await _audio.reverseAudio(path, 'p1_rev');
      _p1ReversedPath = rev;

      // Small pause for dramatic feel then go to handoff
      await Future.delayed(const Duration(milliseconds: 600));
      if (mounted) {
        setState(() => _phase = GamePhase.handOffToP2);
      }
    } else {
      if (mounted) setState(() => _phase = GamePhase.p1Prepare);
    }
  }

  Future<void> _stopP2Recording() async {
    _stopAmplitudeListener();
    final path = await _audio.stopRecording();
    setState(() {
      _isRecording = false;
      _phase = GamePhase.evaluating;
    });

    if (path != null) {
      _p2ImitationPath = path;
      // Reverse imitation to reconstruct the original speech!
      final recon = await _audio.reverseAudio(path, 'p2_recon');
      _p2ReconstructedPath = recon;

      // Calculate AI match score
      final score = await ScoringService.calculateScore(
        originalPath: _p1OriginalPath!,
        reconstructedPath: recon,
      );

      // Award points
      if (score.isWin) {
        _playerTwoScore++;
        await _audio.playChime();
      } else {
        _playerOneScore++;
      }

      await Future.delayed(const Duration(milliseconds: 800));

      if (mounted) {
        setState(() {
          _scoreResult = score;
          _phase = GamePhase.showdown;
        });
      }
    } else {
      if (mounted) setState(() => _phase = GamePhase.p2Listening);
    }
  }

  void _nextRound() {
    _audio.stop();
    setState(() {
      _currentRound++;
      // Swap roles or keep same order
      final temp = _playerOneName;
      _playerOneName = _playerTwoName;
      _playerTwoName = temp;
      _p1Controller.text = _playerOneName;
      _p2Controller.text = _playerTwoName;

      _p1OriginalPath = null;
      _p1ReversedPath = null;
      _p2ImitationPath = null;
      _p2ReconstructedPath = null;
      _scoreResult = null;
      _suggestedPrompt = ChallengePrompts.getRandom();
      _phase = GamePhase.p1Prepare;
    });
  }

  void _resetEntireGame() {
    _audio.stop();
    setState(() {
      _currentRound = 1;
      _playerOneScore = 0;
      _playerTwoScore = 0;
      _p1OriginalPath = null;
      _p1ReversedPath = null;
      _p2ImitationPath = null;
      _p2ReconstructedPath = null;
      _scoreResult = null;
      _phase = GamePhase.welcome;
    });
  }

  // --- UI BUILDERS ---

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0D0E15),
      body: SafeArea(
        child: Column(
          children: [
            _buildTopBar(),
            if (_phase != GamePhase.welcome) _buildScoreAndStepHeader(),
            Expanded(
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 350),
                child: _buildPhaseBody(),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTopBar() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(7),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF8B5CF6), Color(0xFFEC4899)],
                  ),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(Icons.sync_alt_rounded, color: Colors.white, size: 18),
              ),
              const SizedBox(width: 8),
              const Text(
                'تحدي الكلام بالمقلوب',
                style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16),
              ),
            ],
          ),
          if (_phase != GamePhase.welcome)
            IconButton(
              icon: const Icon(Icons.close_rounded, color: Colors.white60),
              tooltip: 'إنهاء التحدي',
              onPressed: () {
                showDialog(
                  context: context,
                  builder: (ctx) => AlertDialog(
                    backgroundColor: const Color(0xFF1E1F2E),
                    title: const Text('العودة للرئيسية؟', style: TextStyle(color: Colors.white)),
                    content: const Text(
                      'هل تريد إنهاء التحدي الحالي وتصفير النقاط؟',
                      style: TextStyle(color: Colors.white70),
                    ),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(ctx),
                        child: const Text('إلغاء', style: TextStyle(color: Colors.white60)),
                      ),
                      ElevatedButton(
                        onPressed: () {
                          Navigator.pop(ctx);
                          _resetEntireGame();
                        },
                        style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFEF4444)),
                        child: const Text('إنهاء اللعبة', style: TextStyle(color: Colors.white)),
                      ),
                    ],
                  ),
                );
              },
            ),
        ],
      ),
    );
  }

  Widget _buildScoreAndStepHeader() {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFF171926),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
      ),
      child: Column(
        children: [
          // Score Row
          Row(
            children: [
              // P1 Score
              Expanded(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const CircleAvatar(
                      radius: 12,
                      backgroundColor: Color(0xFF06B6D4),
                      child: Text('🦁', style: TextStyle(fontSize: 12)),
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        _playerOneName,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: const Color(0xFF06B6D4).withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        '$_playerOneScore ⭐',
                        style: const TextStyle(color: Color(0xFF22D3EE), fontWeight: FontWeight.bold, fontSize: 11),
                      ),
                    ),
                  ],
                ),
              ),

              // Round Badge
              Container(
                margin: const EdgeInsets.symmetric(horizontal: 4),
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  'الجولة $_currentRound',
                  style: const TextStyle(color: Colors.white70, fontSize: 11, fontWeight: FontWeight.w600),
                ),
              ),

              // P2 Score
              Expanded(
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: const Color(0xFFEC4899).withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        '$_playerTwoScore ⭐',
                        style: const TextStyle(color: Color(0xFFF472B6), fontWeight: FontWeight.bold, fontSize: 11),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        _playerTwoName,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13),
                      ),
                    ),
                    const SizedBox(width: 6),
                    const CircleAvatar(
                      radius: 12,
                      backgroundColor: Color(0xFFEC4899),
                      child: Text('🦊', style: TextStyle(fontSize: 12)),
                    ),
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: 10),

          // Mini Step Indicators
          Row(
            children: [
              _buildStepPill('1. السر 🤫', _phase == GamePhase.p1Prepare || _phase == GamePhase.p1Recording),
              const SizedBox(width: 4),
              _buildStepPill('2. التسليم 📱', _phase == GamePhase.handOffToP2),
              const SizedBox(width: 4),
              _buildStepPill('3. الطلاسم 🌀', _phase == GamePhase.p2Listening),
              const SizedBox(width: 4),
              _buildStepPill('4. التقليد 🎙️', _phase == GamePhase.p2Recording),
              const SizedBox(width: 4),
              _buildStepPill('5. الحسم 🏆', _phase == GamePhase.showdown),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildStepPill(String title, bool active) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 4),
        decoration: BoxDecoration(
          color: active ? const Color(0xFF8B5CF6) : Colors.white.withValues(alpha: 0.05),
          borderRadius: BorderRadius.circular(6),
        ),
        child: Text(
          title,
          textAlign: TextAlign.center,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: active ? Colors.white : Colors.white38,
            fontSize: 9.5,
            fontWeight: active ? FontWeight.bold : FontWeight.normal,
          ),
        ),
      ),
    );
  }

  Widget _buildPhaseBody() {
    switch (_phase) {
      case GamePhase.welcome:
        return _buildWelcomeScreen();
      case GamePhase.p1Prepare:
      case GamePhase.p1Recording:
        return _buildP1RecordScreen();
      case GamePhase.handOffToP2:
        return _buildHandOffScreen();
      case GamePhase.p2Listening:
        return _buildP2ListenScreen();
      case GamePhase.p2Recording:
        return _buildP2RecordScreen();
      case GamePhase.evaluating:
        return _buildEvaluatingScreen();
      case GamePhase.showdown:
        return _buildShowdownScreen();
    }
  }

  // 1. WELCOME SCREEN
  Widget _buildWelcomeScreen() {
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Hero Card
          Container(
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF8B5CF6), Color(0xFF6366F1), Color(0xFF4F46E5)],
                begin: Alignment.topRight,
                end: Alignment.bottomLeft,
              ),
              borderRadius: BorderRadius.circular(24),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF8B5CF6).withValues(alpha: 0.35),
                  blurRadius: 25,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: const Text(
                    'لعبة التحدي والضحك للصحاب 👥🔥',
                    style: TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold),
                  ),
                ),
                const SizedBox(height: 14),
                const Text(
                  'تحدي الكلام بالمقلوب\nReverse Talk Showdown!',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                    height: 1.25,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  'شخصين بموبايل واحد: واحد هيسجل جملة سرية والتطبيق هيقلبها طلاسم.. والتاني يحاول يقلدها عشان يرجعها سليمة!',
                  style: TextStyle(color: Colors.white.withValues(alpha: 0.85), fontSize: 13, height: 1.4),
                ),
              ],
            ),
          ),

          const SizedBox(height: 24),

          // Player Setup Card
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: const Color(0xFF171926),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'أسماء المتنافسين ⚔️',
                  style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 15),
                ),
                const SizedBox(height: 14),

                // Player 1 input
                TextField(
                  controller: _p1Controller,
                  style: const TextStyle(color: Colors.white, fontSize: 14),
                  decoration: InputDecoration(
                    prefixIcon: const Padding(
                      padding: EdgeInsets.all(10),
                      child: Text('🦁', style: TextStyle(fontSize: 20)),
                    ),
                    labelText: 'اسم اللاعب الأول (صاحب السر)',
                    labelStyle: TextStyle(color: Colors.white.withValues(alpha: 0.6), fontSize: 12),
                    filled: true,
                    fillColor: const Color(0xFF0F1017),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
                  ),
                  onChanged: (val) => _playerOneName = val.trim().isEmpty ? 'اللاعب الأول' : val.trim(),
                ),

                const SizedBox(height: 12),

                // Player 2 input
                TextField(
                  controller: _p2Controller,
                  style: const TextStyle(color: Colors.white, fontSize: 14),
                  decoration: InputDecoration(
                    prefixIcon: const Padding(
                      padding: EdgeInsets.all(10),
                      child: Text('🦊', style: TextStyle(fontSize: 20)),
                    ),
                    labelText: 'اسم اللاعب الثاني (مقلد الطلاسم)',
                    labelStyle: TextStyle(color: Colors.white.withValues(alpha: 0.6), fontSize: 12),
                    filled: true,
                    fillColor: const Color(0xFF0F1017),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
                  ),
                  onChanged: (val) => _playerTwoName = val.trim().isEmpty ? 'اللاعب الثاني' : val.trim(),
                ),
              ],
            ),
          ),

          const SizedBox(height: 24),

          // Start Button
          ElevatedButton.icon(
            onPressed: () {
              setState(() => _phase = GamePhase.p1Prepare);
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF8B5CF6),
              foregroundColor: Colors.white,
              minimumSize: const Size(double.infinity, 56),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
              elevation: 6,
              shadowColor: const Color(0xFF8B5CF6).withValues(alpha: 0.5),
            ),
            icon: const Icon(Icons.play_arrow_rounded, size: 28),
            label: const Text(
              'ابدأ التحدي الآن! 🚀',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
          ),
          const SizedBox(height: 20),
        ],
      ),
    );
  }

  // 2. PLAYER 1 RECORD SCREEN
  Widget _buildP1RecordScreen() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Column(
        children: [
          const SizedBox(height: 10),

          // Privacy Alert
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              color: const Color(0xFFEF4444).withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFFEF4444).withValues(alpha: 0.3)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.visibility_off_rounded, color: Color(0xFFF87171), size: 18),
                const SizedBox(width: 8),
                Text(
                  'يا $_playerTwoName لف وشك ومتسمعش! 🙈🤫',
                  style: const TextStyle(color: Color(0xFFF87171), fontWeight: FontWeight.bold, fontSize: 12),
                ),
              ],
            ),
          ),

          const SizedBox(height: 16),

          Text(
            'دورك يا $_playerOneName 🦁',
            style: const TextStyle(color: Color(0xFF22D3EE), fontSize: 15, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 4),
          const Text(
            'سجل كلمتك أو جملتك السرية',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.bold),
          ),

          const SizedBox(height: 14),

          // Idea Suggestion Card
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: const Color(0xFF171926),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
            ),
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      '💡 فكرة جاهزة: ${_suggestedPrompt.category}',
                      style: TextStyle(color: Colors.white.withValues(alpha: 0.6), fontSize: 11),
                    ),
                    GestureDetector(
                      onTap: _nextRandomPrompt,
                      child: const Row(
                        children: [
                          Icon(Icons.shuffle_rounded, size: 14, color: Color(0xFFA78BFA)),
                          SizedBox(width: 4),
                          Text('فكرة تانية', style: TextStyle(color: Color(0xFFA78BFA), fontSize: 11, fontWeight: FontWeight.bold)),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  '"${_suggestedPrompt.text}"',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Color(0xFFFBBF24),
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),

          const Spacer(),

          // Waveform
          WaveformVisualizer(
            isRecording: _isRecording,
            isPlaying: false,
            currentAmplitude: _currentAmplitude,
            primaryColor: const Color(0xFF06B6D4),
            secondaryColor: const Color(0xFF8B5CF6),
            height: 70,
          ),

          const Spacer(),

          // Record button
          RecordButton(
            isRecording: _isRecording,
            onStart: () => _startRecording('p1_orig'),
            onStop: _stopP1Recording,
            readyLabel: 'اضغط للتسجيل وسيب الباقي علينا',
            recordingLabel: 'اضغط للإيقاف وقلب الصوت',
          ),

          const SizedBox(height: 30),
        ],
      ),
    );
  }

  // 3. HANDOFF SCREEN (DRAMATIC PASS)
  Widget _buildHandOffScreen() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: const Color(0xFFEC4899).withValues(alpha: 0.15),
              border: Border.all(color: const Color(0xFFEC4899), width: 2),
            ),
            child: const Icon(Icons.phonelink_ring_rounded, color: Color(0xFFEC4899), size: 64),
          ),
          const SizedBox(height: 24),
          const Text(
            'الصوت اتقلب لطلاسم خلاص! 🌀🔒',
            textAlign: TextAlign.center,
            style: TextStyle(color: Color(0xFF34D399), fontSize: 16, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          Text(
            'سلّم الموبايل لـ $_playerTwoName 📱',
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 12),
          Text(
            'دور $_playerTwoName يسمع الطلاسم المعكوسة ويحاول يفك اللغز ويقلدها بدقة عشان يكسب النقطة!',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.white.withValues(alpha: 0.7), fontSize: 13, height: 1.4),
          ),
          const SizedBox(height: 36),
          ElevatedButton.icon(
            onPressed: () {
              setState(() => _phase = GamePhase.p2Listening);
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFEC4899),
              foregroundColor: Colors.white,
              minimumSize: const Size(double.infinity, 56),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
              elevation: 4,
            ),
            icon: const Icon(Icons.hearing_rounded, size: 24),
            label: Text(
              'أنا استلمت الموبايل وجاهز يا $_playerOneName! 🦊🎧',
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }

  // 4. PLAYER 2 LISTEN & PRACTICE
  Widget _buildP2ListenScreen() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Column(
        children: [
          const SizedBox(height: 10),
          Text(
            'دورك يا $_playerTwoName 🦊',
            style: const TextStyle(color: Color(0xFFF472B6), fontSize: 15, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 4),
          const Text(
            'اسمع الطلاسم المعكوسة! 🌀',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          Text(
            'اسمع المقطع كذا مرة، وجرب زر التبطئة (0.5x) عشان تركز في أصوات الحروف',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.white.withValues(alpha: 0.65), fontSize: 12),
          ),

          const SizedBox(height: 20),

          if (_p1ReversedPath != null)
            AudioPlayerCard(
              title: 'الطلاسم المعكوسة للجملة السرية',
              subtitle: 'كررها في سرك ونغّمها قبل ما تسجل',
              audioPath: _p1ReversedPath!,
              accentColor: const Color(0xFFEC4899),
              leadingIcon: Icons.loop_rounded,
            ),

          const Spacer(),

          // Tip
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: const Color(0xFF171926),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: [
                const Icon(Icons.tips_and_updates_rounded, color: Color(0xFFFBBF24), size: 20),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'نصيحة: قلّد النغمة ومطّة الصوت حتى لو حسيت إنك بتقول لغة فضائية!',
                    style: TextStyle(color: Colors.white.withValues(alpha: 0.8), fontSize: 11),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 16),

          ElevatedButton.icon(
            onPressed: () {
              _audio.stop();
              setState(() => _phase = GamePhase.p2Recording);
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF10B981),
              foregroundColor: Colors.white,
              minimumSize: const Size(double.infinity, 54),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
            ),
            icon: const Icon(Icons.mic_external_on_rounded, size: 24),
            label: const Text(
              'أنا حفظت النغمة وجاهز أسجل تقليدي! 🎙️🔥',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
            ),
          ),

          const SizedBox(height: 30),
        ],
      ),
    );
  }

  // 5. PLAYER 2 RECORD IMITATION
  Widget _buildP2RecordScreen() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Column(
        children: [
          const SizedBox(height: 10),
          Text(
            '$_playerTwoName 🎙️🦊',
            style: const TextStyle(color: Color(0xFF10B981), fontSize: 15, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 4),
          const Text(
            'قلّد الطلاسم وسجلها بصوتك!',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          Text(
            'قول نفس النغمة والطلاسم اللي سمعتها من ثواني',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.white.withValues(alpha: 0.65), fontSize: 12),
          ),

          const Spacer(),

          WaveformVisualizer(
            isRecording: _isRecording,
            isPlaying: false,
            currentAmplitude: _currentAmplitude,
            primaryColor: const Color(0xFF10B981),
            secondaryColor: const Color(0xFF06B6D4),
            height: 80,
          ),

          const Spacer(),

          RecordButton(
            isRecording: _isRecording,
            onStart: () => _startRecording('p2_imit'),
            onStop: _stopP2Recording,
            readyLabel: 'اضغط وسجل تقليدك للطلاسم',
            recordingLabel: 'اضغط للإيقاف وفك الشفرة',
          ),

          const SizedBox(height: 30),
        ],
      ),
    );
  }

  // 6. EVALUATING (SUSPENSE)
  Widget _buildEvaluatingScreen() {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.all(28),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: const Color(0xFF8B5CF6).withValues(alpha: 0.15),
            ),
            child: const CircularProgressIndicator(
              color: Color(0xFF8B5CF6),
              strokeWidth: 4,
            ),
          ),
          const SizedBox(height: 24),
          const Text(
            'جاري قلب تقليدك وفك الشفرة... 🌀',
            style: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          Text(
            'لحظة الحسم وتقييم دقة التقليد!',
            style: TextStyle(color: Colors.white.withValues(alpha: 0.6), fontSize: 13),
          ),
        ],
      ),
    );
  }

  // 7. SHOWDOWN (FINAL REVEAL)
  Widget _buildShowdownScreen() {
    final score = _scoreResult;

    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Winner & Score Card
          if (score != null)
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: score.isWin
                      ? [const Color(0xFF10B981).withValues(alpha: 0.3), const Color(0xFF06B6D4).withValues(alpha: 0.15)]
                      : [const Color(0xFFEF4444).withValues(alpha: 0.3), const Color(0xFF8B5CF6).withValues(alpha: 0.15)],
                  begin: Alignment.topRight,
                  end: Alignment.bottomLeft,
                ),
                borderRadius: BorderRadius.circular(24),
                border: Border.all(
                  color: score.isWin ? const Color(0xFF10B981) : const Color(0xFFEF4444),
                  width: 1.5,
                ),
              ),
              child: Column(
                children: [
                  Text(
                    score.emoji,
                    style: const TextStyle(fontSize: 48),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    score.title,
                    style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                    decoration: BoxDecoration(
                      color: Colors.black26,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      'دقة المطابقة الصوتية: ${score.percentage}%',
                      style: TextStyle(
                        color: score.isWin ? const Color(0xFF34D399) : const Color(0xFFFCA5A5),
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    score.comment,
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.white.withValues(alpha: 0.9), fontSize: 13, height: 1.3),
                  ),
                  const SizedBox(height: 12),
                  // Point verdict
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      score.isWin
                          ? '🎉 فاز بالنقطة: $_playerTwoName (+1)'
                          : '🔒 الجملة فضلت سرية! فاز بالنقطة: $_playerOneName (+1)',
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12),
                    ),
                  ),
                ],
              ),
            ),

          const SizedBox(height: 20),

          // Audio Players
          if (_p1OriginalPath != null)
            AudioPlayerCard(
              title: 'الجملة الأصلية ($_playerOneName 🦁)',
              subtitle: 'الكلام اللي اتسجل في بداية الجولة',
              audioPath: _p1OriginalPath!,
              accentColor: const Color(0xFF06B6D4),
              leadingIcon: Icons.record_voice_over_rounded,
            ),

          if (_p2ReconstructedPath != null)
            AudioPlayerCard(
              title: 'النتيجة بعد فك العكس ($_playerTwoName 🦊)',
              subtitle: 'صوت تقليد الطلاسم لما قلبناه - هل طلع مفهوم؟',
              audioPath: _p2ReconstructedPath!,
              accentColor: const Color(0xFF10B981),
              leadingIcon: Icons.auto_awesome_rounded,
            ),

          if (_p2ImitationPath != null)
            AudioPlayerCard(
              title: 'تسجيل الطلاسم الفضائية (للضحك 😂)',
              subtitle: 'صوت تقليد الطلاسم قبل ما نعكسه!',
              audioPath: _p2ImitationPath!,
              accentColor: const Color(0xFFF59E0B),
              leadingIcon: Icons.sentiment_very_satisfied_rounded,
            ),

          const SizedBox(height: 20),

          // Action Buttons
          Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: _nextRound,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF8B5CF6),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  ),
                  icon: const Icon(Icons.replay_rounded),
                  label: const Text('الجولة التالية (تبديل الأدوار) 🔥', style: TextStyle(fontWeight: FontWeight.bold)),
                ),
              ),
            ],
          ),

          const SizedBox(height: 10),

          OutlinedButton.icon(
            onPressed: _resetEntireGame,
            style: OutlinedButton.styleFrom(
              foregroundColor: Colors.white70,
              side: BorderSide(color: Colors.white.withValues(alpha: 0.15)),
              padding: const EdgeInsets.symmetric(vertical: 12),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            ),
            icon: const Icon(Icons.home_rounded, size: 18),
            label: const Text('العودة لشاشة البداية'),
          ),

          const SizedBox(height: 24),
        ],
      ),
    );
  }
}
