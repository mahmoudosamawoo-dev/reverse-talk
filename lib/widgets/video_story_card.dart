import 'dart:async';
import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import '../services/audio_manager.dart';
import '../services/scoring_service.dart';
import '../services/ai_transcriber.dart';
import '../theme/app_theme.dart';

class VideoStoryModal extends StatefulWidget {
  final String originalPath;
  final String reversedPath;
  final String reconstructedPath;
  final ScoreResult scoreResult;
  final AITranscriptionResult aiResult;
  final String promptPhrase;

  const VideoStoryModal({
    super.key,
    required this.originalPath,
    required this.reversedPath,
    required this.reconstructedPath,
    required this.scoreResult,
    required this.aiResult,
    required this.promptPhrase,
  });

  @override
  State<VideoStoryModal> createState() => _VideoStoryModalState();
}

class _VideoStoryModalState extends State<VideoStoryModal>
    with SingleTickerProviderStateMixin {
  final AudioManager _audio = AudioManager();
  late AnimationController _animController;
  int _currentPlayingStage = -1; // -1: none, 0: orig, 1: rev, 2: recon
  Timer? _sequenceTimer;

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _sequenceTimer?.cancel();
    _animController.dispose();
    _audio.stop();
    super.dispose();
  }

  Future<void> _playSequence() async {
    _sequenceTimer?.cancel();
    setState(() => _currentPlayingStage = 0);

    // 1. Play Original
    await _audio.playFile(widget.originalPath);
    await Future.delayed(const Duration(seconds: 3));

    if (!mounted) return;
    setState(() => _currentPlayingStage = 1);

    // 2. Play Reversed Gibberish
    await _audio.playFile(widget.reversedPath);
    await Future.delayed(const Duration(seconds: 3));

    if (!mounted) return;
    setState(() => _currentPlayingStage = 2);

    // 3. Play Reconstructed Result
    await _audio.playFile(widget.reconstructedPath);
    await Future.delayed(const Duration(seconds: 3));

    if (!mounted) return;
    setState(() => _currentPlayingStage = -1);
  }

  Future<void> _shareStory() async {
    try {
      await Share.shareXFiles(
        [XFile(widget.reconstructedPath)],
        text: 'تحدي الكلام بالمقلوب على تيك توك وريلز! النتيجة: ${widget.scoreResult.percentage}% 🎬🔥\nالجملة: "${widget.promptPhrase}"\n#ReverseTalk #تحدي_الكلام_بالمقلوب',
      );
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      child: Container(
        width: double.infinity,
        constraints: const BoxConstraints(maxHeight: 680),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(28),
          border: Border.all(color: AppColors.borderClay, width: 2.5),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF2B2D38).withValues(alpha: 0.15),
              blurRadius: 30,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(26),
          child: Column(
            children: [
              // Header
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                color: Colors.white,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(7),
                          decoration: const BoxDecoration(
                            color: AppColors.coral,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(Icons.videocam_rounded, color: Colors.white, size: 16),
                        ),
                        const SizedBox(width: 8),
                        const Text(
                          'قالب فيديو التيك توك والريلز (9:16) 🎬',
                          style: TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.w900, fontSize: 13),
                        ),
                      ],
                    ),
                    IconButton(
                      icon: const Icon(Icons.close_rounded, color: AppColors.textSecondary, size: 20),
                      onPressed: () => Navigator.pop(context),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1, color: AppColors.borderClay),

              // 9:16 Vertical Story Body
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    children: [
                      // Hashtag badge
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
                        decoration: BoxDecoration(
                          color: AppColors.purple.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: AppColors.purple.withValues(alpha: 0.3)),
                        ),
                        child: const Text(
                          '#ReverseTalkChallenge 🔥',
                          style: TextStyle(color: AppColors.purpleDark, fontWeight: FontWeight.w900, fontSize: 11.5),
                        ),
                      ),
                      const SizedBox(height: 14),

                      // Score Circle
                      Container(
                        width: 96,
                        height: 96,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: AppColors.primary,
                          border: Border.all(color: Colors.white, width: 3),
                          boxShadow: [
                            BoxShadow(
                              color: AppColors.primaryDark.withValues(alpha: 0.35),
                              blurRadius: 15,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: Center(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                '${widget.scoreResult.percentage}%',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 26,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                              const Text(
                                'تطابق',
                                style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold),
                              ),
                            ],
                          ),
                        ),
                      ),

                      const SizedBox(height: 14),
                      Text(
                        widget.scoreResult.title,
                        style: const TextStyle(color: AppColors.textPrimary, fontSize: 18, fontWeight: FontWeight.w900),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '"${widget.promptPhrase}"',
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: AppColors.yellowDark, fontSize: 16, fontWeight: FontWeight.w900),
                      ),

                      const SizedBox(height: 16),

                      // AI Subtitle Box
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: AppColors.bgCardSubtle,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: AppColors.borderClay, width: 1.5),
                        ),
                        child: Row(
                          children: [
                            const Text('🤖', style: TextStyle(fontSize: 22)),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'ما سمعه الذكاء الاصطناعي:',
                                    style: TextStyle(color: AppColors.textSecondary, fontSize: 10.5, fontWeight: FontWeight.bold),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    '«${widget.aiResult.transcribedText}»',
                                    style: TextStyle(
                                      color: widget.aiResult.isAccurate ? AppColors.primaryDark : AppColors.coralDark,
                                      fontWeight: FontWeight.w900,
                                      fontSize: 13.5,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 16),

                      // Sequence Trackers
                      _buildStageTile(
                        number: '1',
                        title: 'الصوت الأصلي 🎙️',
                        isActive: _currentPlayingStage == 0,
                        color: AppColors.secondary,
                      ),
                      _buildStageTile(
                        number: '2',
                        title: 'الصوت المعكوس (الطلاسم) 🌀',
                        isActive: _currentPlayingStage == 1,
                        color: AppColors.purple,
                      ),
                      _buildStageTile(
                        number: '3',
                        title: 'النتيجة بعد فك العكس ✨',
                        isActive: _currentPlayingStage == 2,
                        color: AppColors.primary,
                      ),

                      const SizedBox(height: 16),

                      // Play Story Sequence button
                      ElevatedButton.icon(
                        onPressed: _playSequence,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.secondary,
                          foregroundColor: Colors.white,
                          minimumSize: const Size(double.infinity, 48),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                        ),
                        icon: Icon(
                          _currentPlayingStage >= 0 ? Icons.graphic_eq_rounded : Icons.play_arrow_rounded,
                          size: 20,
                        ),
                        label: Text(
                          _currentPlayingStage >= 0 ? 'جاري العرض المتسلسل...' : 'تشغيل العرض المتسلسل للمشاهدين 🎧',
                          style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 13),
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              // Bottom Share CTA
              Container(
                padding: const EdgeInsets.all(14),
                color: Colors.white,
                child: ElevatedButton.icon(
                  onPressed: _shareStory,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.coral,
                    foregroundColor: Colors.white,
                    minimumSize: const Size(double.infinity, 50),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                    elevation: 3,
                  ),
                  icon: const Icon(Icons.share_rounded, size: 20),
                  label: const Text(
                    'مشاركة الفيديو على تيك توك / إنستجرام 🚀',
                    style: TextStyle(fontWeight: FontWeight.w900, fontSize: 14),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStageTile({
    required String number,
    required String title,
    required bool isActive,
    required Color color,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: isActive ? color.withValues(alpha: 0.15) : Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isActive ? color : AppColors.borderClay,
          width: 1.5,
        ),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 11,
            backgroundColor: isActive ? color : AppColors.borderClay,
            child: Text(
              number,
              style: const TextStyle(color: Colors.white, fontSize: 10.5, fontWeight: FontWeight.bold),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              title,
              style: TextStyle(
                color: isActive ? color : AppColors.textPrimary,
                fontSize: 12.5,
                fontWeight: isActive ? FontWeight.w900 : FontWeight.w700,
              ),
            ),
          ),
          if (isActive)
            Icon(Icons.volume_up_rounded, color: color, size: 18),
        ],
      ),
    );
  }
}
