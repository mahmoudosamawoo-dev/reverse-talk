import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:share_plus/share_plus.dart';
import '../services/audio_effects_service.dart';
import '../services/audio_manager.dart';
import '../services/storage_service.dart';
import '../theme/app_theme.dart';
import '../widgets/minimalist_waveform.dart';
import 'record_challenge_screen.dart';

class ChallengeDetailScreen extends StatefulWidget {
  final SavedChallenge challenge;

  const ChallengeDetailScreen({
    super.key,
    required this.challenge,
  });

  @override
  State<ChallengeDetailScreen> createState() => _ChallengeDetailScreenState();
}

class _ChallengeDetailScreenState extends State<ChallengeDetailScreen> {
  final AudioManager _audio = AudioManager();
  String? _activeAudioPath;
  double _playbackSpeed = 1.0;
  bool _isComparing = false;
  StreamSubscription<PlayerState>? _playerSub;

  // Voice effects on reversed gibberish
  VoiceEffectType _selectedVoiceEffect = VoiceEffectType.normal;
  final Map<VoiceEffectType, String> _effectAudioPaths = {};

  @override
  void initState() {
    super.initState();
    _playerSub = _audio.onPlayerStateChanged.listen((state) {
      if (state == PlayerState.completed || state == PlayerState.stopped) {
        if (_isComparing && _activeAudioPath == widget.challenge.originalPath) {
          // Play second track in comparison
          _playSecondCompareTrack();
        } else {
          if (mounted) {
            setState(() {
              _activeAudioPath = null;
              _isComparing = false;
            });
          }
        }
      }
    });
  }

  @override
  void dispose() {
    _playerSub?.cancel();
    _audio.stop();
    super.dispose();
  }

  Future<void> _playReversedWithEffect(VoiceEffectType effect) async {
    final revPath = widget.challenge.reversedPath;
    if (revPath.isEmpty) return;
    HapticFeedback.selectionClick();

    if (_activeAudioPath != null) {
      await _audio.stop();
      if (_selectedVoiceEffect == effect && _activeAudioPath == (_effectAudioPaths[effect] ?? revPath)) {
        setState(() {
          _activeAudioPath = null;
          _isComparing = false;
        });
        return;
      }
    }

    setState(() {
      _selectedVoiceEffect = effect;
      _isComparing = false;
    });

    String path = revPath;
    if (effect.requiresPcmProcessing) {
      if (!_effectAudioPaths.containsKey(effect)) {
        path = await AudioEffectsService.getAudioWithEffect(
          inputPath: revPath,
          effect: effect,
          outputKey: 'detail_${widget.challenge.id}',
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

  Future<void> _playSecondCompareTrack() async {
    final secondPath = widget.challenge.reconstructedPath.isNotEmpty
        ? widget.challenge.reconstructedPath
        : widget.challenge.reversedPath;

    if (secondPath.isNotEmpty && mounted) {
      setState(() => _activeAudioPath = secondPath);
      await _audio.playFile(secondPath);
    } else {
      if (mounted) {
        setState(() {
          _activeAudioPath = null;
          _isComparing = false;
        });
      }
    }
  }

  Future<void> _togglePlay(String path, {double speed = 1.0}) async {
    if (path.isEmpty) return;
    HapticFeedback.selectionClick();

    if (_activeAudioPath == path) {
      await _audio.stop();
      setState(() {
        _activeAudioPath = null;
        _isComparing = false;
      });
    } else {
      setState(() {
        _activeAudioPath = path;
        _isComparing = false;
      });
      await _audio.playFile(path, speed: speed);
    }
  }

  Future<void> _startSequentialCompare() async {
    if (widget.challenge.originalPath.isEmpty) return;
    HapticFeedback.selectionClick();

    if (_isComparing) {
      await _audio.stop();
      setState(() {
        _isComparing = false;
        _activeAudioPath = null;
      });
      return;
    }

    setState(() {
      _isComparing = true;
      _activeAudioPath = widget.challenge.originalPath;
    });

    await _audio.playFile(widget.challenge.originalPath);
  }

  Future<void> _shareChallenge() async {
    final path = widget.challenge.reconstructedPath.isNotEmpty
        ? widget.challenge.reconstructedPath
        : widget.challenge.originalPath;

    if (path.isEmpty) return;
    HapticFeedback.selectionClick();

    try {
      await Share.shareXFiles(
        [XFile(path)],
        text: 'اسمع الطلاسم ومحاولة تقليدها من لعبة بالعكس! نسبة التطابق ${widget.challenge.score}%',
      );
    } catch (_) {}
  }

  Future<void> _confirmDelete() async {
    HapticFeedback.selectionClick();
    final shouldDelete = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text(
          'حذف التحدي',
          style: TextStyle(
            color: AppColors.textPrimary,
            fontSize: 16,
            fontWeight: FontWeight.w600,
          ),
        ),
        content: const Text(
          'هل تريد حذف هذا التحدي وتسجيلاته نهائياً من الأرشيف؟',
          style: TextStyle(
            color: AppColors.textSecondary,
            fontSize: 13,
            height: 1.4,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('إلغاء', style: TextStyle(color: AppColors.textSecondary)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('حذف', style: TextStyle(color: AppColors.recordRed, fontWeight: FontWeight.w600)),
          ),
        ],
      ),
    );

    if (shouldDelete == true && mounted) {
      await _audio.stop();
      await StorageService.deleteChallenge(widget.challenge.id);
      if (mounted) Navigator.pop(context, true);
    }
  }

  void _openNewChallenge() {
    _audio.stop();
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (ctx) => const RecordChallengeScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final item = widget.challenge;
    final pct = item.score;

    String rankText;
    if (pct >= 85) {
      rankText = 'أسطورة! التطابق شبه كامل';
    } else if (pct >= 60) {
      rankText = 'قريب جداً! بس فيها شوية طلاسم';
    } else {
      rankText = 'طلاسم فضائية ملهاش علاقة بالأصل!';
    }

    return Scaffold(
      backgroundColor: AppColors.bgLight,
      body: SafeArea(
        child: Column(
          children: [
            // Header
            _buildHeader(),

            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // 1. Hero Score Card
                    Container(
                      padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 20),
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
                          Text(
                            '$pct%',
                            style: const TextStyle(
                              color: AppColors.textPrimary,
                              fontSize: 56,
                              fontWeight: FontWeight.w700,
                              letterSpacing: -1.5,
                            ),
                          ),
                          const SizedBox(height: 2),
                          const Text(
                            'نسبة تطابق التقليد',
                            style: TextStyle(
                              color: AppColors.textSecondary,
                              fontSize: 13.5,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          const SizedBox(height: 10),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                                decoration: BoxDecoration(
                                  color: AppColors.bgLight,
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(color: AppColors.border, width: 0.8),
                                ),
                                child: Text(
                                  rankText,
                                  style: const TextStyle(
                                    color: AppColors.textPrimary,
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                decoration: BoxDecoration(
                                  color: AppColors.bgLight,
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(color: AppColors.border, width: 0.8),
                                ),
                                child: Text(
                                  item.modeTitle,
                                  style: const TextStyle(
                                    color: AppColors.textSecondary,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),

                    // Sequential Compare Action
                    GestureDetector(
                      onTap: _startSequentialCompare,
                      behavior: HitTestBehavior.opaque,
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 18),
                        decoration: BoxDecoration(
                          color: _isComparing ? AppColors.primary : Colors.white,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: _isComparing ? AppColors.primary : AppColors.border,
                            width: 0.8,
                          ),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              _isComparing ? Icons.stop_rounded : Icons.compare_arrows_rounded,
                              size: 20,
                              color: _isComparing ? Colors.white : AppColors.textPrimary,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              _isComparing ? 'جارِ تشغيل المقارنة ورا بعض...' : 'اسمع الفرق ورا بعض (الأصل ثم التقليد)',
                              style: TextStyle(
                                color: _isComparing ? Colors.white : AppColors.textPrimary,
                                fontSize: 13.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),

                    // Section Title
                    const Text(
                      'تسجيلات الجولة الكاملة',
                      style: TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 12),

                    // Track 1: Original Audio
                    _buildTrackCard(
                      title: '1. الصوت الأصلي',
                      subtitle: 'الجملة الأولى قبل ما تتعكس',
                      path: item.originalPath,
                      isActive: _activeAudioPath == item.originalPath,
                      onPlay: () => _togglePlay(item.originalPath),
                    ),
                    const SizedBox(height: 10),

                    // Track 2: Reversed Audio (The Gibberish)
                    _buildTrackCard(
                      title: '2. الطلاسم المعكوسة',
                      subtitle: 'الصوت المقلوب اللي اللاعب سمعه',
                      path: item.reversedPath,
                      isActive: _activeAudioPath == item.reversedPath,
                      onPlay: () => _togglePlay(item.reversedPath, speed: _playbackSpeed),
                      trailing: GestureDetector(
                        onTap: () {
                          HapticFeedback.selectionClick();
                          setState(() => _playbackSpeed = _playbackSpeed == 1.0 ? 0.7 : 1.0);
                          if (_activeAudioPath == item.reversedPath) {
                            _audio.setSpeed(_playbackSpeed);
                          }
                        },
                        behavior: HitTestBehavior.opaque,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: AppColors.bgLight,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: AppColors.border, width: 0.8),
                          ),
                          child: Text(
                            '${_playbackSpeed}x',
                            style: const TextStyle(
                              color: AppColors.textSecondary,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),

                    // Voice Effect Selector for Reversed Gibberish
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: AppColors.border, width: 0.8),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'جرّب نبرات ومؤثرات الطلاسم:',
                            style: TextStyle(
                              color: AppColors.textSecondary,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: VoiceEffectType.values.map((eff) {
                              final isSelected = _selectedVoiceEffect == eff;
                              return GestureDetector(
                                onTap: () => _playReversedWithEffect(eff),
                                behavior: HitTestBehavior.opaque,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                                  decoration: BoxDecoration(
                                    color: isSelected ? AppColors.primary : AppColors.bgLight,
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(
                                      color: isSelected ? AppColors.primary : AppColors.border,
                                      width: 0.8,
                                    ),
                                  ),
                                  child: Text(
                                    eff.label,
                                    style: TextStyle(
                                      color: isSelected ? Colors.white : AppColors.textPrimary,
                                      fontSize: 11,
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
                    const SizedBox(height: 10),

                    // Track 3: Reconstructed Imitation
                    _buildTrackCard(
                      title: '3. تقليد صاحبك لما اتعكس',
                      subtitle: 'المحاولة بعد العكس للمقارنة بالأصل',
                      path: item.reconstructedPath,
                      isActive: _activeAudioPath == item.reconstructedPath,
                      onPlay: () => _togglePlay(item.reconstructedPath),
                    ),
                    const SizedBox(height: 10),

                    // Multiplayer Round Leaderboard
                    if (item.attempts.length > 1) ...[
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(color: AppColors.border, width: 0.8),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                const Text(
                                  'ترتيب صدارة الشلّة في هذه الجولة',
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
                                    '${item.attempts.length} متسابقين',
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
                            ...(List<PlayerAttempt>.from(item.attempts)
                                  ..sort((a, b) => b.score.compareTo(a.score)))
                                .asMap()
                                .entries
                                .map((entry) {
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
                                        if (att.reconstructedPath.isNotEmpty) ...[
                                          const SizedBox(width: 10),
                                          GestureDetector(
                                            onTap: () => _togglePlay(att.reconstructedPath),
                                            behavior: HitTestBehavior.opaque,
                                            child: Container(
                                              padding: const EdgeInsets.all(4),
                                              decoration: const BoxDecoration(
                                                color: AppColors.primary,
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
                                      ],
                                    ),
                                  ],
                                ),
                              );
                            }),
                          ],
                        ),
                      ),
                      const SizedBox(height: 10),
                    ],
                    const SizedBox(height: 28),

                    // Action Buttons
                    // 1. Share
                    GestureDetector(
                      onTap: _shareChallenge,
                      behavior: HitTestBehavior.opaque,
                      child: Container(
                        height: 48,
                        decoration: BoxDecoration(
                          color: AppColors.primary,
                          borderRadius: BorderRadius.circular(24),
                        ),
                        child: const Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.share_outlined, color: Colors.white, size: 18),
                            SizedBox(width: 8),
                            Text(
                              'مشاركة التحدي مع صحابك',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),

                    // 2. Play New Round
                    GestureDetector(
                      onTap: _openNewChallenge,
                      behavior: HitTestBehavior.opaque,
                      child: Container(
                        height: 48,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(24),
                          border: Border.all(color: AppColors.border, width: 0.8),
                        ),
                        child: const Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.play_arrow_rounded, color: AppColors.textPrimary, size: 20),
                            SizedBox(width: 6),
                            Text(
                              'العب جولة جديدة',
                              style: TextStyle(
                                color: AppColors.textPrimary,
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
      decoration: const BoxDecoration(
        color: AppColors.bgLight,
        border: Border(bottom: BorderSide(color: AppColors.border, width: 0.8)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              GestureDetector(
                onTap: () {
                  HapticFeedback.selectionClick();
                  _audio.stop();
                  Navigator.pop(context);
                },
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
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.challenge.title,
                    style: const TextStyle(
                      color: AppColors.textPrimary,
                      fontSize: 16.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 1),
                  Text(
                    widget.challenge.date,
                    style: const TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 11.5,
                    ),
                  ),
                ],
              ),
            ],
          ),
          Row(
            children: [
              GestureDetector(
                onTap: _shareChallenge,
                behavior: HitTestBehavior.opaque,
                child: Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                    border: Border.all(color: AppColors.border, width: 0.8),
                  ),
                  child: const Icon(Icons.share_outlined, color: AppColors.textPrimary, size: 18),
                ),
              ),
              const SizedBox(width: 8),
              GestureDetector(
                onTap: _confirmDelete,
                behavior: HitTestBehavior.opaque,
                child: Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                    border: Border.all(color: AppColors.border, width: 0.8),
                  ),
                  child: const Icon(Icons.delete_outline_rounded, color: AppColors.recordRed, size: 18),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildTrackCard({
    required String title,
    required String subtitle,
    required String path,
    required bool isActive,
    required VoidCallback onPlay,
    Widget? trailing,
  }) {
    final hasAudio = path.isNotEmpty;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isActive ? AppColors.primary : AppColors.border,
          width: isActive ? 1.2 : 0.8,
        ),
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      color: AppColors.textPrimary,
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 11.5,
                    ),
                  ),
                ],
              ),
              Row(
                children: [
                  if (trailing != null) ...[
                    trailing,
                    const SizedBox(width: 10),
                  ],
                  GestureDetector(
                    onTap: hasAudio ? onPlay : null,
                    behavior: HitTestBehavior.opaque,
                    child: Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: hasAudio ? AppColors.primary : AppColors.border,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        isActive ? Icons.pause_rounded : Icons.play_arrow_rounded,
                        color: Colors.white,
                        size: 20,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
          if (isActive) ...[
            const SizedBox(height: 12),
            MinimalistWaveform(
              isPlaying: true,
              height: 20,
              barCount: 22,
              color: AppColors.textPrimary,
            ),
          ],
        ],
      ),
    );
  }
}
