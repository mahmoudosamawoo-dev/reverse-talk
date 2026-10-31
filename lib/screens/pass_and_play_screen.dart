import 'dart:async';
import 'package:flutter/material.dart';
import 'package:record/record.dart';
import '../services/audio_manager.dart';
import '../services/scoring_service.dart';
import '../widgets/audio_player_card.dart';
import '../widgets/record_button.dart';
import '../widgets/waveform_visualizer.dart';

enum PassPlayStep {
  playerOneRecord, // Player 1 records original
  playerTwoListen, // Player 2 listens to reversed
  playerTwoRecord, // Player 2 records imitation
  finalReveal,     // Final comparison & score
}

class PassAndPlayScreen extends StatefulWidget {
  const PassAndPlayScreen({super.key});

  @override
  State<PassAndPlayScreen> createState() => _PassAndPlayScreenState();
}

class _PassAndPlayScreenState extends State<PassAndPlayScreen> {
  final AudioManager _audio = AudioManager();
  PassPlayStep _currentStep = PassPlayStep.playerOneRecord;

  String? _originalAudioPath;
  String? _reversedOriginalPath;
  String? _imitationAudioPath;
  String? _reconstructedImitationPath;

  bool _isRecording = false;
  bool _isProcessing = false;
  double? _currentAmplitude;
  StreamSubscription<Amplitude>? _ampSub;

  ScoreResult? _scoreResult;

  @override
  void initState() {
    super.initState();
    _ampSub = _audio.onAmplitudeChanged.listen((amp) {
      if (mounted && _isRecording) {
        setState(() => _currentAmplitude = amp.current);
      }
    });
  }

  @override
  void dispose() {
    _ampSub?.cancel();
    _audio.stop();
    super.dispose();
  }

  Future<void> _startRecording(String key) async {
    final hasPerm = await _audio.hasPermission();
    if (!hasPerm) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('يرجى منح إذن المايكروفون لبدء التسجيل')),
        );
      }
      return;
    }

    await _audio.startRecording(key);
    setState(() {
      _isRecording = true;
    });
  }

  Future<void> _stopPlayerOneRecord() async {
    setState(() => _isProcessing = true);
    final path = await _audio.stopRecording();
    setState(() => _isRecording = false);

    if (path != null) {
      _originalAudioPath = path;
      // Reverse original audio
      final revPath = await _audio.reverseAudio(path, 'player1_rev');
      setState(() {
        _reversedOriginalPath = revPath;
        _isProcessing = false;
        _currentStep = PassPlayStep.playerTwoListen;
      });
    } else {
      setState(() => _isProcessing = false);
    }
  }

  Future<void> _stopPlayerTwoRecord() async {
    setState(() => _isProcessing = true);
    final path = await _audio.stopRecording();
    setState(() => _isRecording = false);

    if (path != null) {
      _imitationAudioPath = path;
      // Reverse imitation audio to reconstruct original words
      final reconPath = await _audio.reverseAudio(path, 'player2_recon');
      _reconstructedImitationPath = reconPath;

      // Calculate similarity score
      final score = await ScoringService.calculateScore(
        originalPath: _originalAudioPath!,
        reconstructedPath: reconPath,
      );

      // Play victory chime if high score
      if (score.isWin) {
        await _audio.playChime();
      }

      setState(() {
        _scoreResult = score;
        _isProcessing = false;
        _currentStep = PassPlayStep.finalReveal;
      });
    } else {
      setState(() => _isProcessing = false);
    }
  }

  void _restartGame() {
    _audio.stop();
    setState(() {
      _currentStep = PassPlayStep.playerOneRecord;
      _originalAudioPath = null;
      _reversedOriginalPath = null;
      _imitationAudioPath = null;
      _reconstructedImitationPath = null;
      _scoreResult = null;
      _isRecording = false;
      _isProcessing = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0F1017),
      appBar: AppBar(
        title: const Text('تحدي الأصدقاء (Pass & Play)'),
        backgroundColor: Colors.transparent,
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            tooltip: 'إعادة البدء',
            onPressed: _restartGame,
          ),
        ],
      ),
      body: SafeArea(
        child: _isProcessing
            ? _buildProcessingView()
            : AnimatedSwitcher(
                duration: const Duration(milliseconds: 300),
                child: _buildStepContent(),
              ),
      ),
    );
  }

  Widget _buildStepIndicator() {
    final steps = ['سجل الأصلي', 'اسمع الطلاسم', 'قلد الطلاسم', 'الحسم!'];
    final activeIndex = _currentStep.index;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        children: List.generate(steps.length, (i) {
          final isDone = i < activeIndex;
          final isCurrent = i == activeIndex;
          return Expanded(
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    children: [
                      Container(
                        height: 4,
                        decoration: BoxDecoration(
                          color: isDone || isCurrent
                              ? const Color(0xFF8B5CF6)
                              : Colors.white.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        steps[i],
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: isCurrent ? FontWeight.bold : FontWeight.normal,
                          color: isCurrent
                              ? Colors.white
                              : isDone
                                  ? const Color(0xFF8B5CF6)
                                  : Colors.white38,
                        ),
                      ),
                    ],
                  ),
                ),
                if (i < steps.length - 1) const SizedBox(width: 6),
              ],
            ),
          );
        }),
      ),
    );
  }

  Widget _buildProcessingView() {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: const Color(0xFF8B5CF6).withOpacity(0.12),
              shape: BoxShape.circle,
            ),
            child: const CircularProgressIndicator(
              color: Color(0xFF8B5CF6),
              strokeWidth: 3,
            ),
          ),
          const SizedBox(height: 20),
          const Text(
            'جاري قلب الصوت وفك الشفرات...',
            style: TextStyle(
              color: Colors.white,
              fontSize: 16,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStepContent() {
    switch (_currentStep) {
      case PassPlayStep.playerOneRecord:
        return _buildStepOne();
      case PassPlayStep.playerTwoListen:
        return _buildStepTwo();
      case PassPlayStep.playerTwoRecord:
        return _buildStepThree();
      case PassPlayStep.finalReveal:
        return _buildStepFour();
    }
  }

  // STEP 1: PLAYER 1 RECORDS
  Widget _buildStepOne() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Column(
        children: [
          _buildStepIndicator(),
          const Spacer(),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            decoration: BoxDecoration(
              color: const Color(0xFF8B5CF6).withOpacity(0.15),
              borderRadius: BorderRadius.circular(20),
            ),
            child: const Text(
              'اللاعب الأول 👤',
              style: TextStyle(color: Color(0xFFA78BFA), fontWeight: FontWeight.bold, fontSize: 13),
            ),
          ),
          const SizedBox(height: 12),
          const Text(
            'سجل جملتك أو كلمتك السرية',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          Text(
            'قول مثل، إيفيه، أو جملة قصيرة من 3 إلى 5 كلمات',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.white.withOpacity(0.6), fontSize: 13),
          ),
          const SizedBox(height: 30),
          WaveformVisualizer(
            isRecording: _isRecording,
            isPlaying: false,
            currentAmplitude: _currentAmplitude,
            primaryColor: const Color(0xFF8B5CF6),
            secondaryColor: const Color(0xFFEC4899),
          ),
          const Spacer(),
          RecordButton(
            isRecording: _isRecording,
            onStart: () => _startRecording('player1_orig'),
            onStop: _stopPlayerOneRecord,
            readyLabel: 'اضغط للتسجيل وتحدي صاحبك',
          ),
          const SizedBox(height: 40),
        ],
      ),
    );
  }

  // STEP 2: PLAYER 2 LISTENS
  Widget _buildStepTwo() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Column(
        children: [
          _buildStepIndicator(),
          const Spacer(),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            decoration: BoxDecoration(
              color: const Color(0xFF06B6D4).withOpacity(0.15),
              borderRadius: BorderRadius.circular(20),
            ),
            child: const Text(
              'اللاعب الثاني 👥',
              style: TextStyle(color: Color(0xFF22D3EE), fontWeight: FontWeight.bold, fontSize: 13),
            ),
          ),
          const SizedBox(height: 12),
          const Text(
            'استمع للطلاسم المعكوسة! 🌀',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          Text(
            'اسمع الصوت المقلوب كويس وركز في الحروف عشان تقدر تقلده في الخطوة الجاية',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.white.withOpacity(0.6), fontSize: 13),
          ),
          const SizedBox(height: 24),
          if (_reversedOriginalPath != null)
            AudioPlayerCard(
              title: 'الطلاسم المعكوسة',
              subtitle: 'استخدم أزرار السرعة 0.5x أو 0.75x لتسهيل الحفظ',
              audioPath: _reversedOriginalPath!,
              accentColor: const Color(0xFF06B6D4),
              leadingIcon: Icons.loop_rounded,
            ),
          const Spacer(),
          ElevatedButton.icon(
            onPressed: () {
              _audio.stop();
              setState(() {
                _currentStep = PassPlayStep.playerTwoRecord;
              });
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF06B6D4),
              foregroundColor: Colors.black87,
              minimumSize: const Size(double.infinity, 54),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              elevation: 4,
            ),
            icon: const Icon(Icons.mic_external_on_rounded, size: 24),
            label: const Text(
              'أنا حفظتها وجاهز أقلدها! 🎙️',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
          ),
          const SizedBox(height: 40),
        ],
      ),
    );
  }

  // STEP 3: PLAYER 2 RECORDS IMITATION
  Widget _buildStepThree() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Column(
        children: [
          _buildStepIndicator(),
          const Spacer(),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            decoration: BoxDecoration(
              color: const Color(0xFFF59E0B).withOpacity(0.15),
              borderRadius: BorderRadius.circular(20),
            ),
            child: const Text(
              'اللاعب الثاني 🎙️',
              style: TextStyle(color: Color(0xFFFBBF24), fontWeight: FontWeight.bold, fontSize: 13),
            ),
          ),
          const SizedBox(height: 12),
          const Text(
            'دورك تقلد الطلاسم!',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          Text(
            'قول نفس الأصوات الغريبة اللي سمعتها بالضبط بنفس النغمة',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.white.withOpacity(0.6), fontSize: 13),
          ),
          const SizedBox(height: 30),
          WaveformVisualizer(
            isRecording: _isRecording,
            isPlaying: false,
            currentAmplitude: _currentAmplitude,
            primaryColor: const Color(0xFFF59E0B),
            secondaryColor: const Color(0xFFEF4444),
          ),
          const Spacer(),
          RecordButton(
            isRecording: _isRecording,
            onStart: () => _startRecording('player2_imit'),
            onStop: _stopPlayerTwoRecord,
            readyLabel: 'اضغط وقلد الأصوات المقلوبة',
          ),
          const SizedBox(height: 40),
        ],
      ),
    );
  }

  // STEP 4: REVEAL & FINAL COMPARISON
  Widget _buildStepFour() {
    final score = _scoreResult;

    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
      child: Column(
        children: [
          _buildStepIndicator(),
          const SizedBox(height: 16),

          // Score Banner
          if (score != null)
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: score.isWin
                      ? [const Color(0xFF8B5CF6).withOpacity(0.3), const Color(0xFF06B6D4).withOpacity(0.2)]
                      : [const Color(0xFFEF4444).withOpacity(0.3), const Color(0xFFF59E0B).withOpacity(0.2)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(24),
                border: Border.all(
                  color: score.isWin ? const Color(0xFF8B5CF6) : const Color(0xFFEF4444),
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
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'نسبة التطابق الصوتي: ${score.percentage}%',
                    style: TextStyle(
                      color: score.isWin ? const Color(0xFF34D399) : const Color(0xFFFCA5A5),
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    score.comment,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Colors.white.withOpacity(0.85),
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
            ),

          const SizedBox(height: 20),

          // Audio Player 1: Original
          if (_originalAudioPath != null)
            AudioPlayerCard(
              title: 'الصوت الأصلي (اللاعب الأول)',
              subtitle: 'الجملة الأصلية اللي اتسجلت في البداية',
              audioPath: _originalAudioPath!,
              accentColor: const Color(0xFF8B5CF6),
              leadingIcon: Icons.record_voice_over_rounded,
            ),

          // Audio Player 2: Reconstructed from imitation
          if (_reconstructedImitationPath != null)
            AudioPlayerCard(
              title: 'نتيجة التقليد (بعد العكس)',
              subtitle: 'صوت اللاعب الثاني لما قلبناه عشان نكشف الكلام!',
              audioPath: _reconstructedImitationPath!,
              accentColor: const Color(0xFF10B981),
              leadingIcon: Icons.auto_awesome_rounded,
            ),

          // Audio Player 3: Raw Imitation (for extra laughs!)
          if (_imitationAudioPath != null)
            AudioPlayerCard(
              title: 'تسجيل تقليد الطلاسم (ضحك إضافي! 😂)',
              subtitle: 'صوت اللاعب الثاني وهو بيقلد الأصوات الفضائية',
              audioPath: _imitationAudioPath!,
              accentColor: const Color(0xFFF59E0B),
              leadingIcon: Icons.record_voice_over_outlined,
            ),

          const SizedBox(height: 24),

          // Action buttons
          Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: _restartGame,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF8B5CF6),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  ),
                  icon: const Icon(Icons.replay_rounded),
                  label: const Text('جولة جديدة 🔥', style: TextStyle(fontWeight: FontWeight.bold)),
                ),
              ),
            ],
          ),

          const SizedBox(height: 30),
        ],
      ),
    );
  }
}
