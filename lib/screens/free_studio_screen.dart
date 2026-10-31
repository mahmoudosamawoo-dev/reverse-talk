import 'dart:async';
import 'package:flutter/material.dart';
import 'package:record/record.dart';
import '../services/audio_manager.dart';
import '../widgets/audio_player_card.dart';
import '../widgets/record_button.dart';
import '../widgets/waveform_visualizer.dart';

class FreeStudioScreen extends StatefulWidget {
  const FreeStudioScreen({super.key});

  @override
  State<FreeStudioScreen> createState() => _FreeStudioScreenState();
}

class _FreeStudioScreenState extends State<FreeStudioScreen> {
  final AudioManager _audio = AudioManager();

  bool _isRecording = false;
  bool _isProcessing = false;
  double? _currentAmplitude;
  StreamSubscription<Amplitude>? _ampSub;

  String? _recordedPath;
  String? _reversedPath;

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

    await _audio.startRecording('studio_rec');
    setState(() => _isRecording = true);
  }

  Future<void> _stopRecording() async {
    setState(() => _isProcessing = true);
    final path = await _audio.stopRecording();
    setState(() => _isRecording = false);

    if (path != null) {
      _recordedPath = path;
      final rev = await _audio.reverseAudio(path, 'studio_rev');
      setState(() {
        _reversedPath = rev;
        _isProcessing = false;
      });
    } else {
      setState(() => _isProcessing = false);
    }
  }

  void _reset() {
    _audio.stop();
    setState(() {
      _recordedPath = null;
      _reversedPath = null;
      _isRecording = false;
      _isProcessing = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0F1017),
      appBar: AppBar(
        title: const Text('استوديو العكس الحر 🎛️'),
        backgroundColor: Colors.transparent,
        elevation: 0,
        actions: [
          if (_reversedPath != null)
            IconButton(
              icon: const Icon(Icons.delete_outline_rounded),
              tooltip: 'تسجيل جديد',
              onPressed: _reset,
            ),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Header description
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: const Color(0xFF1E1F2E),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: Colors.white.withOpacity(0.06)),
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: const Color(0xFFEC4899).withOpacity(0.15),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.graphic_eq_rounded, color: Color(0xFFEC4899), size: 24),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'مختبر الأصوات السريع',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            'سجل أي صوت، أغنية، أو كلمة واقلبها فوراً واستمتع بسماعها أو مشاركتها!',
                            style: TextStyle(
                              color: Colors.white.withOpacity(0.6),
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 24),

              // Visualizer
              WaveformVisualizer(
                isRecording: _isRecording,
                isPlaying: false,
                currentAmplitude: _currentAmplitude,
                primaryColor: const Color(0xFFEC4899),
                secondaryColor: const Color(0xFF8B5CF6),
                height: 80,
              ),

              const SizedBox(height: 24),

              // Recording Button
              Center(
                child: _isProcessing
                    ? const CircularProgressIndicator(color: Color(0xFFEC4899))
                    : RecordButton(
                        isRecording: _isRecording,
                        onStart: _startRecording,
                        onStop: _stopRecording,
                        readyLabel: 'اضغط لتسجيل أي صوت',
                      ),
              ),

              const SizedBox(height: 24),

              // Results Cards
              if (_reversedPath != null) ...[
                const Divider(color: Colors.white10, height: 32),
                const Text(
                  'المقاطع الصوتية الناتجة ✨',
                  style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 12),
                AudioPlayerCard(
                  title: 'الصوت المعكوس (Melted) 🌀',
                  subtitle: 'صوتك بالمقلوب - اسمع الكلمات الغريبة الناتجة',
                  audioPath: _reversedPath!,
                  accentColor: const Color(0xFFEC4899),
                  leadingIcon: Icons.swap_horiz_rounded,
                ),
                const SizedBox(height: 10),
                if (_recordedPath != null)
                  AudioPlayerCard(
                    title: 'الصوت الأصلي 🎙️',
                    subtitle: 'المقطع الخام قبل العكس',
                    audioPath: _recordedPath!,
                    accentColor: const Color(0xFF8B5CF6),
                    leadingIcon: Icons.mic_rounded,
                  ),
              ],

              const SizedBox(height: 30),
            ],
          ),
        ),
      ),
    );
  }
}
