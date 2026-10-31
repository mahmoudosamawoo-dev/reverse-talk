import 'package:flutter/material.dart';
import '../models/preset_phrase.dart';
import '../services/audio_manager.dart';
import '../widgets/audio_player_card.dart';
import '../widgets/record_button.dart';
import '../widgets/waveform_visualizer.dart';

class SoloGuessScreen extends StatefulWidget {
  const SoloGuessScreen({super.key});

  @override
  State<SoloGuessScreen> createState() => _SoloGuessScreenState();
}

class _SoloGuessScreenState extends State<SoloGuessScreen> {
  final AudioManager _audio = AudioManager();
  final List<PresetPhrase> _phrases = PresetPhrasesData.phrases;
  PresetPhrase? _selectedPhrase;

  bool _isRecording = false;
  bool _isProcessing = false;
  bool _revealed = false;

  String? _recordedPath;
  String? _reversedPath;

  @override
  void dispose() {
    _audio.stop();
    super.dispose();
  }

  Future<void> _startRecording() async {
    final hasPerm = await _audio.hasPermission();
    if (!hasPerm) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('يرجى منح إذن المايكروفون')),
        );
      }
      return;
    }

    await _audio.startRecording('solo_${_selectedPhrase?.id ?? "custom"}');
    setState(() => _isRecording = true);
  }

  Future<void> _stopRecording() async {
    setState(() => _isProcessing = true);
    final path = await _audio.stopRecording();
    setState(() => _isRecording = false);

    if (path != null) {
      _recordedPath = path;
      final rev = await _audio.reverseAudio(path, 'solo_rev');
      setState(() {
        _reversedPath = rev;
        _isProcessing = false;
      });
    } else {
      setState(() => _isProcessing = false);
    }
  }

  void _resetChallenge() {
    _audio.stop();
    setState(() {
      _recordedPath = null;
      _reversedPath = null;
      _revealed = false;
      _isRecording = false;
      _isProcessing = false;
    });
  }

  Color _getDifficultyColor(String diff) {
    switch (diff) {
      case 'سهل':
        return const Color(0xFF10B981);
      case 'متوسط':
        return const Color(0xFFF59E0B);
      case 'حريف':
        return const Color(0xFFEF4444);
      default:
        return const Color(0xFF8B5CF6);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0F1017),
      appBar: AppBar(
        title: const Text('ألغاز وتحديات الطلاسم 🧩'),
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      body: SafeArea(
        child: _selectedPhrase == null ? _buildPhraseList() : _buildActiveChallenge(),
      ),
    );
  }

  Widget _buildPhraseList() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'اختر عبارة أو لغز للتحدي 🎯',
                style: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 4),
              Text(
                'سجلها بصوتك وشوف هتتحول لطلاسم إزاي وخلي صحابك يخمنوها!',
                style: TextStyle(color: Colors.white.withOpacity(0.6), fontSize: 13),
              ),
            ],
          ),
        ),
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
            itemCount: _phrases.length,
            itemBuilder: (context, index) {
              final item = _phrases[index];
              final diffColor = _getDifficultyColor(item.difficulty);

              return Container(
                margin: const EdgeInsets.only(bottom: 12),
                decoration: BoxDecoration(
                  color: const Color(0xFF1E1F2E),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: Colors.white.withOpacity(0.06)),
                ),
                child: Material(
                  color: Colors.transparent,
                  borderRadius: BorderRadius.circular(18),
                  child: ListTile(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  title: Text(
                    item.title,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 15,
                    ),
                  ),
                  subtitle: Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(
                            color: diffColor.withOpacity(0.15),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            item.difficulty,
                            style: TextStyle(color: diffColor, fontSize: 11, fontWeight: FontWeight.bold),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          item.category,
                          style: TextStyle(color: Colors.white.withOpacity(0.5), fontSize: 11),
                        ),
                      ],
                    ),
                  ),
                  trailing: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: const Color(0xFF8B5CF6).withOpacity(0.15),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.arrow_forward_ios_rounded, color: Color(0xFF8B5CF6), size: 14),
                  ),
                  onTap: () {
                    setState(() {
                      _selectedPhrase = item;
                      _resetChallenge();
                    });
                  },
                ),
              ),
            );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildActiveChallenge() {
    final phrase = _selectedPhrase!;
    final diffColor = _getDifficultyColor(phrase.difficulty);

    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Back button
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              onPressed: () {
                _audio.stop();
                setState(() => _selectedPhrase = null);
              },
              icon: const Icon(Icons.arrow_forward_rounded, size: 16, color: Colors.white70),
              label: const Text('تغيير التحدي', style: TextStyle(color: Colors.white70)),
            ),
          ),

          // Phrase Card
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [const Color(0xFF8B5CF6).withOpacity(0.25), const Color(0xFF1E1F2E)],
                begin: Alignment.topRight,
                end: Alignment.bottomLeft,
              ),
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: const Color(0xFF8B5CF6).withOpacity(0.4)),
            ),
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: diffColor.withOpacity(0.2),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        phrase.difficulty,
                        style: TextStyle(color: diffColor, fontSize: 12, fontWeight: FontWeight.bold),
                      ),
                    ),
                    Text(
                      phrase.category,
                      style: TextStyle(color: Colors.white.withOpacity(0.6), fontSize: 12),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Text(
                  _revealed ? phrase.title : '❓❓❓',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  '💡 تلميح: ${phrase.hint}',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.white.withOpacity(0.7), fontSize: 13),
                ),
                const SizedBox(height: 12),
                TextButton(
                  onPressed: () => setState(() => _revealed = !_revealed),
                  child: Text(
                    _revealed ? 'إخفاء الجملة 🙈' : 'إظهار الجملة الأصلية 👁️',
                    style: const TextStyle(color: Color(0xFFA78BFA), fontSize: 13),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 24),

          if (_reversedPath == null) ...[
            const Text(
              'الخطوة: سجل الجملة بصوتك عشان نقلبها',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.white70, fontSize: 14),
            ),
            const SizedBox(height: 20),
            WaveformVisualizer(
              isRecording: _isRecording,
              isPlaying: false,
              primaryColor: const Color(0xFF8B5CF6),
              secondaryColor: const Color(0xFF06B6D4),
            ),
            const SizedBox(height: 30),
            Center(
              child: _isProcessing
                  ? const CircularProgressIndicator(color: Color(0xFF8B5CF6))
                  : RecordButton(
                      isRecording: _isRecording,
                      onStart: _startRecording,
                      onStop: _stopRecording,
                      readyLabel: 'اضغط وسجل بصوتك',
                    ),
            ),
          ] else ...[
            AudioPlayerCard(
              title: 'الطلاسم المعكوسة للجملة 🌀',
              subtitle: 'شغلها لصاحبك وخمنوا هي جملة إيه!',
              audioPath: _reversedPath!,
              accentColor: const Color(0xFF06B6D4),
              leadingIcon: Icons.psychology_rounded,
            ),
            const SizedBox(height: 12),
            if (_recordedPath != null)
              AudioPlayerCard(
                title: 'تسجيلك الأصلي 🎙️',
                subtitle: 'الصوت الأصلي قبل العكس',
                audioPath: _recordedPath!,
                accentColor: const Color(0xFF8B5CF6),
                leadingIcon: Icons.mic_rounded,
              ),
            const SizedBox(height: 20),
            ElevatedButton.icon(
              onPressed: _resetChallenge,
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF8B5CF6),
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              ),
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('تسجيل محاولة جديدة', style: TextStyle(fontWeight: FontWeight.bold)),
            ),
          ],

          const SizedBox(height: 30),
        ],
      ),
    );
  }
}
