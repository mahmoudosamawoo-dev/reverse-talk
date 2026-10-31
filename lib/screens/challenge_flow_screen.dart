import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:record/record.dart';
import 'package:share_plus/share_plus.dart';
import '../models/game_model.dart';
import '../models/celebrity_packs.dart';
import '../services/audio_manager.dart';
import '../services/audio_effects.dart';
import '../services/scoring_service.dart';
import '../services/ai_transcriber.dart';
import '../services/storage_service.dart';
import '../theme/app_theme.dart';
import '../widgets/audio_player_card.dart';
import '../widgets/bouncy_3d_button.dart';
import '../widgets/glowing_orb_button.dart';
import '../widgets/retro_cassette_deck.dart';
import '../widgets/waveform_visualizer.dart';
import '../widgets/time_bomb_indicator.dart';
import '../widgets/video_story_card.dart';
import '../widgets/confetti_overlay.dart';

class ChallengeFlowScreen extends StatefulWidget {
  final bool initialTimeBomb;
  final CelebrityQuote? initialCelebrityQuote;

  const ChallengeFlowScreen({
    super.key,
    this.initialTimeBomb = false,
    this.initialCelebrityQuote,
  });

  @override
  State<ChallengeFlowScreen> createState() => _ChallengeFlowScreenState();
}

class _ChallengeFlowScreenState extends State<ChallengeFlowScreen> {
  final AudioManager _audio = AudioManager();

  // 0: Start Recording (P1)
  // 1: Reversed Audio (Listen)
  // 2: Second Player Records (P2)
  // 3: Result & See Rest (Showdown)
  int _step = 0;

  // Prompts & Celebrity
  late ChallengePrompt _suggestedPrompt;
  CelebrityQuote? _selectedCelebrityQuote;

  // Feature Toggles & State
  VoiceFilter _selectedVoiceFilter = VoiceFilter.normal;
  late bool _isTimeBombMode;
  bool _bombExploded = false;

  StreamSubscription<PlayerState>? _playerSub;
  bool _isPlayingAudio = false;

  @override
  void initState() {
    super.initState();
    _isTimeBombMode = widget.initialTimeBomb;
    _selectedCelebrityQuote = widget.initialCelebrityQuote;
    if (widget.initialCelebrityQuote != null) {
      _suggestedPrompt = ChallengePrompt(
        widget.initialCelebrityQuote!.quote,
        widget.initialCelebrityQuote!.celebrity,
      );
    } else {
      _suggestedPrompt = ChallengePrompts.getRandom();
    }

    _playerSub = _audio.onPlayerStateChanged.listen((state) {
      if (mounted) {
        setState(() => _isPlayingAudio = state == PlayerState.playing);
      }
    });
  }

  // Paths
  String? _originalAudioPath;
  String? _reversedAudioPath;
  String? _imitationAudioPath;
  String? _reconstructedAudioPath;

  // Recording & Processing state
  bool _isRecording = false;
  bool _isProcessing = false;
  double? _currentAmplitude;
  StreamSubscription<Amplitude>? _ampSub;

  // Score & AI
  ScoreResult? _scoreResult;
  AITranscriptionResult? _aiResult;
  bool _isSavedToArchive = false;

  // Selected extra audio to inspect in Step 4
  int _selectedExtraAudioIndex = 0; // 0: Original, 1: Reversed P1, 2: Raw imitation

  @override
  void dispose() {
    _playerSub?.cancel();
    _stopAmplitudeListener();
    _audio.stop();
    super.dispose();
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

  void _nextRandomPrompt() {
    setState(() {
      _selectedCelebrityQuote = null;
      _suggestedPrompt = ChallengePrompts.getRandom();
    });
  }

  void _openCelebritySheet() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) {
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 44,
                  height: 4,
                  decoration: BoxDecoration(color: AppColors.borderClay, borderRadius: BorderRadius.circular(2)),
                ),
              ),
              const SizedBox(height: 14),
              const Text(
                'اختر إيفيه من نجوم السينما 🌟🎬',
                textAlign: TextAlign.center,
                style: TextStyle(color: AppColors.textPrimary, fontSize: 18, fontWeight: FontWeight.w900),
              ),
              const SizedBox(height: 6),
              const Text(
                'إيفيهات شهيرة جاهزة للتحدي',
                textAlign: TextAlign.center,
                style: TextStyle(color: AppColors.textSecondary, fontSize: 12.5),
              ),
              const SizedBox(height: 14),
              Expanded(
                child: ListView.builder(
                  itemCount: CelebrityPacksData.quotes.length,
                  itemBuilder: (c, idx) {
                    final item = CelebrityPacksData.quotes[idx];
                    return Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: AppColors.borderClay, width: 1.5),
                        boxShadow: [
                          BoxShadow(
                            color: const Color(0xFF2B2D38).withValues(alpha: 0.04),
                            blurRadius: 6,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      child: Material(
                        color: Colors.transparent,
                        child: ListTile(
                          leading: CircleAvatar(
                            backgroundColor: AppColors.yellow.withValues(alpha: 0.2),
                            child: Text(item.avatarEmoji, style: const TextStyle(fontSize: 18)),
                          ),
                          title: Text(
                            item.quote,
                            style: const TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.w900, fontSize: 14),
                          ),
                          subtitle: Text(
                            '${item.celebrity} - ${item.characterOrWork}',
                            style: const TextStyle(color: AppColors.textSecondary, fontSize: 11.5),
                          ),
                          trailing: const Icon(Icons.arrow_forward_ios_rounded, color: AppColors.secondaryDark, size: 14),
                          onTap: () {
                            setState(() {
                              _selectedCelebrityQuote = item;
                              _suggestedPrompt = ChallengePrompt(item.quote, item.celebrity);
                            });
                            Navigator.pop(ctx);
                          },
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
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
    _startAmplitudeListener();
    setState(() => _isRecording = true);
  }

  // STEP 1 FINISHED -> GO TO STEP 2
  Future<void> _stopStepOneRecording() async {
    _stopAmplitudeListener();
    setState(() {
      _isRecording = false;
      _isProcessing = true;
    });

    final path = await _audio.stopRecording();
    if (path != null) {
      _originalAudioPath = path;

      // Apply Voice Filter if selected
      String filteredPath = path;
      if (_selectedVoiceFilter != VoiceFilter.normal) {
        final outFilterPath = path.replaceAll('.wav', '_filtered.wav');
        filteredPath = await AudioEffects.applyFilter(
          inputPath: path,
          outputPath: outFilterPath,
          filter: _selectedVoiceFilter,
        );
      }

      // Reverse audio
      final rev = await _audio.reverseAudio(filteredPath, 'step1_rev');
      _reversedAudioPath = rev;

      if (mounted) {
        setState(() {
          _isProcessing = false;
          _step = 1; // Go to Page 2: Reversed Audio
        });
      }
    } else {
      if (mounted) setState(() => _isProcessing = false);
    }
  }

  // STEP 3 FINISHED -> GO TO STEP 4
  Future<void> _stopStepThreeRecording() async {
    _stopAmplitudeListener();
    setState(() {
      _isRecording = false;
      _isProcessing = true;
    });

    final path = await _audio.stopRecording();
    if (path != null) {
      _imitationAudioPath = path;
      final recon = await _audio.reverseAudio(path, 'step2_recon');
      _reconstructedAudioPath = recon;

      // Calculate score
      final score = await ScoringService.calculateScore(
        originalPath: _originalAudioPath!,
        reconstructedPath: recon,
      );

      // AI Auto-Transcription
      final promptText = _selectedCelebrityQuote?.quote ?? _suggestedPrompt.text;
      final ai = AITranscriber.transcribe(
        originalPrompt: promptText,
        matchPercentage: score.percentage,
      );

      if (score.isWin) {
        await _audio.playChime();
        HapticFeedback.heavyImpact();
      } else {
        HapticFeedback.mediumImpact();
      }

      // Record to user stats & achievements
      await StorageService.recordGameResult(
        score: score.percentage,
        isWin: score.isWin,
        isTimeBomb: _isTimeBombMode,
      );

      await Future.delayed(const Duration(milliseconds: 600));

      if (mounted) {
        setState(() {
          _scoreResult = score;
          _aiResult = ai;
          _isProcessing = false;
          _step = 3; // Go to Page 4: Results & See Rest
        });
      }
    } else {
      if (mounted) setState(() => _isProcessing = false);
    }
  }

  void _onTimeBombExploded() {
    _stopAmplitudeListener();
    _audio.stopRecording();
    setState(() {
      _isRecording = false;
      _bombExploded = true;
    });

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: const Text(
          '💥 كااااابوووم! انـفـجـرت الـقـنـبـلـة!',
          textAlign: TextAlign.center,
          style: TextStyle(color: AppColors.coralDark, fontWeight: FontWeight.w900),
        ),
        content: const Text(
          'الوقت خلص قبل ما تلحق تقلد الطلاسم!\nالسر فضل مستخبي وصاحبك كسب التحدي ده!',
          textAlign: TextAlign.center,
          style: TextStyle(color: AppColors.textPrimary, height: 1.4),
        ),
        actions: [
          Bouncy3DButton(
            onPressed: () {
              Navigator.pop(ctx);
              _restartFlow();
            },
            primaryColor: AppColors.coral,
            shadowColor: AppColors.coralDark,
            child: const Text('المحاولة مرة أخرى 🔄', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 15)),
          ),
        ],
      ),
    );
  }

  Future<void> _saveToLibrary() async {
    if (_originalAudioPath == null || _reconstructedAudioPath == null || _scoreResult == null) return;

    final promptTitle = _selectedCelebrityQuote?.quote ?? _suggestedPrompt.text;
    final now = DateTime.now();
    final dateStr = '${now.day}/${now.month} ${now.hour}:${now.minute.toString().padLeft(2, '0')}';

    final item = SavedChallenge(
      id: now.millisecondsSinceEpoch.toString(),
      title: promptTitle,
      date: dateStr,
      originalPath: _originalAudioPath!,
      reversedPath: _reversedAudioPath ?? '',
      reconstructedPath: _reconstructedAudioPath!,
      score: _scoreResult!.percentage,
      aiText: _aiResult?.transcribedText ?? '',
    );

    await StorageService.saveChallenge(item);
    setState(() => _isSavedToArchive = true);
    HapticFeedback.lightImpact();

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تم حفظ التحدي بنجاح في أرشيفك! 📁✨')),
      );
    }
  }

  void _restartFlow() {
    _audio.stop();
    setState(() {
      _step = 0;
      _originalAudioPath = null;
      _reversedAudioPath = null;
      _imitationAudioPath = null;
      _reconstructedAudioPath = null;
      _scoreResult = null;
      _aiResult = null;
      _isRecording = false;
      _isProcessing = false;
      _bombExploded = false;
      _isSavedToArchive = false;
      _suggestedPrompt = ChallengePrompts.getRandom();
      _selectedCelebrityQuote = null;
    });
  }

  void _openVideoStoryModal() {
    if (_originalAudioPath == null || _reversedAudioPath == null || _reconstructedAudioPath == null || _scoreResult == null || _aiResult == null) {
      return;
    }

    showDialog(
      context: context,
      builder: (ctx) => VideoStoryModal(
        originalPath: _originalAudioPath!,
        reversedPath: _reversedAudioPath!,
        reconstructedPath: _reconstructedAudioPath!,
        scoreResult: _scoreResult!,
        aiResult: _aiResult!,
        promptPhrase: _selectedCelebrityQuote?.quote ?? _suggestedPrompt.text,
      ),
    );
  }

  Future<void> _shareResult() async {
    if (_reconstructedAudioPath == null) return;
    try {
      await Share.shareXFiles(
        [XFile(_reconstructedAudioPath!)],
        text: 'شوف نتيجتي في تحدي الكلام بالمقلوب! نسبة التطابق: ${_scoreResult?.percentage ?? 80}% 🎙️🔄\n#ReverseTalk',
      );
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bgLight,
      body: SafeArea(
        child: ConfettiOverlay(
          showConfetti: _step == 3 && (_scoreResult?.isWin ?? false),
          child: Column(
            children: [
              _buildHeader(),
              Expanded(
                child: _isProcessing
                    ? _buildProcessingView()
                    : AnimatedSwitcher(
                        duration: const Duration(milliseconds: 300),
                        child: _buildCurrentPage(),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeader() {
    final stepLabels = ['1. التسجيل', '2. المعكوس', '3. التقليد', '4. النتيجة'];

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(bottom: BorderSide(color: AppColors.borderClay, width: 1.5)),
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Row(
                  children: [
                    IconButton(
                      icon: const Icon(Icons.arrow_forward_rounded, color: AppColors.textPrimary), // RTL back arrow
                      tooltip: 'الرئيسية',
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
                      onPressed: () {
                        _audio.stop();
                        if (Navigator.canPop(context)) {
                          Navigator.pop(context);
                        }
                      },
                    ),
                    const SizedBox(width: 4),
                    Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: AppColors.primary,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(Icons.sync_alt_rounded, color: Colors.white, size: 16),
                    ),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Text(
                        'بالعكس 🔄',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.w900, fontSize: 16),
                      ),
                    ),
                  ],
                ),
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Time Bomb Toggle in Header
                  GestureDetector(
                    onTap: () {
                      setState(() => _isTimeBombMode = !_isTimeBombMode);
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: _isTimeBombMode ? AppColors.coral.withValues(alpha: 0.15) : AppColors.bgCardSubtle,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: _isTimeBombMode ? AppColors.coral : AppColors.borderClay,
                          width: 1.2,
                        ),
                      ),
                      child: Text(
                        _isTimeBombMode ? '💣 قنبلة' : '💣 مؤقت',
                        style: TextStyle(
                          color: _isTimeBombMode ? AppColors.coralDark : AppColors.textSecondary,
                          fontSize: 11,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                  ),
                  if (_step > 0) ...[
                    const SizedBox(width: 4),
                    TextButton.icon(
                      onPressed: _restartFlow,
                      style: TextButton.styleFrom(
                        foregroundColor: AppColors.textSecondary,
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      icon: const Icon(Icons.refresh_rounded, size: 15),
                      label: const Text('إعادة', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold)),
                    ),
                  ],
                ],
              ),
            ],
          ),
          const SizedBox(height: 12),
          // Step progress indicator
          Row(
            children: List.generate(4, (index) {
              final isCurrent = _step == index;
              final isDone = _step > index;

              return Expanded(
                child: Container(
                  margin: EdgeInsets.only(right: index == 0 ? 0 : 4, left: index == 3 ? 0 : 4),
                  child: Column(
                    children: [
                      Container(
                        height: 5,
                        decoration: BoxDecoration(
                          color: isCurrent
                              ? AppColors.secondary
                              : isDone
                                  ? AppColors.primary
                                  : AppColors.borderClay,
                          borderRadius: BorderRadius.circular(3),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        stepLabels[index],
                        textAlign: TextAlign.center,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: isCurrent
                              ? AppColors.textPrimary
                              : isDone
                                  ? AppColors.primaryDark
                                  : AppColors.textMuted,
                          fontSize: 10.5,
                          fontWeight: isCurrent || isDone ? FontWeight.w900 : FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }),
          ),
        ],
      ),
    );
  }

  Widget _buildProcessingView() {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.all(26),
            decoration: BoxDecoration(
              color: AppColors.secondary.withValues(alpha: 0.15),
              shape: BoxShape.circle,
            ),
            child: const CircularProgressIndicator(color: AppColors.secondary, strokeWidth: 4),
          ),
          const SizedBox(height: 20),
          const Text(
            'جاري قلب الصوت وفك الشفرات... 🌀',
            style: TextStyle(color: AppColors.textPrimary, fontSize: 18, fontWeight: FontWeight.w900),
          ),
          const SizedBox(height: 6),
          const Text(
            'الذكاء الاصطناعي بيستعد لتقييم النتيجة!',
            style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
          ),
        ],
      ),
    );
  }

  Widget _buildCurrentPage() {
    switch (_step) {
      case 0:
        return _buildPage1Record();
      case 1:
        return _buildPage2ReversedListen();
      case 2:
        return _buildPage3SecondPlayerRecord();
      case 3:
      default:
        return _buildPage4ResultAndRest();
    }
  }

  // ==========================================
  // 1. PAGE 1: START RECORDING (سجّل جملتك)
  // ==========================================
  Widget _buildPage1Record() {
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
      child: Column(
        children: [
          const Text(
            'سجّل جملتك العادية 🎙️',
            textAlign: TextAlign.center,
            style: TextStyle(color: AppColors.textPrimary, fontSize: 22, fontWeight: FontWeight.w900),
          ),
          const SizedBox(height: 2),
          const Text(
            'قول أي كلمة أو إيفيه.. والتطبيق هيعكسه لطلاسم!',
            textAlign: TextAlign.center,
            style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
          ),

          const SizedBox(height: 10),

          // Suggested phrase or Celebrity Card
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: AppColors.borderClay, width: 2),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF2B2D38).withValues(alpha: 0.04),
                  blurRadius: 10,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      _selectedCelebrityQuote != null
                          ? '🌟 إيفيه ${_selectedCelebrityQuote!.celebrity}'
                          : '💡 فكرة (${_suggestedPrompt.category})',
                      style: const TextStyle(color: AppColors.textSecondary, fontSize: 11, fontWeight: FontWeight.bold),
                    ),
                    Row(
                      children: [
                        GestureDetector(
                          onTap: _openCelebritySheet,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: AppColors.yellow.withValues(alpha: 0.2),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: const Text('نجوم السينما 🎬', style: TextStyle(color: AppColors.yellowDark, fontSize: 10, fontWeight: FontWeight.w900)),
                          ),
                        ),
                        const SizedBox(width: 8),
                        GestureDetector(
                          onTap: _nextRandomPrompt,
                          child: const Icon(Icons.shuffle_rounded, size: 16, color: AppColors.secondaryDark),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  '"${_selectedCelebrityQuote?.quote ?? _suggestedPrompt.text}"',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 16.5,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 10),

          // Voice Filters Selector (Crazy Voice Filters!)
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Row(
                children: [
                  Icon(Icons.auto_fix_high_rounded, color: AppColors.purpleDark, size: 16),
                  SizedBox(width: 6),
                  Text(
                    'فلاتر ومغيرات الصوت المجنونة 🎭',
                    style: TextStyle(color: AppColors.textPrimary, fontSize: 12.5, fontWeight: FontWeight.w900),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    _buildFilterChip(VoiceFilter.normal, 'عادي 🎙️'),
                    _buildFilterChip(VoiceFilter.chipmunk, 'سنجاب 🐿️'),
                    _buildFilterChip(VoiceFilter.monster, 'وحش 👹'),
                    _buildFilterChip(VoiceFilter.robot, 'روبوت 🤖'),
                    _buildFilterChip(VoiceFilter.alien, 'فضائي 🛸'),
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: 10),

          // Retro Animated Cassette Deck
          RetroCassetteDeck(
            mode: _isRecording ? CassetteMode.recording : (_isPlayingAudio ? CassetteMode.playing : CassetteMode.idle),
            isReverse: false,
            amplitude: _currentAmplitude,
            label: _selectedCelebrityQuote != null ? 'إيفيه: ${_selectedCelebrityQuote!.celebrity}' : 'SIDE A • تسجيلك الأصلي 🎙️',
            subLabel: _isRecording ? 'RECORDING 🔴' : 'TAPE READY • 44.1kHz',
          ),

          const SizedBox(height: 8),

          // Waveform
          WaveformVisualizer(
            isRecording: _isRecording,
            isPlaying: false,
            currentAmplitude: _currentAmplitude,
            primaryColor: AppColors.primary,
            secondaryColor: AppColors.secondary,
            height: 48,
          ),

          const SizedBox(height: 12),

          // Glowing Orb Record button
          GlowingOrbButton(
            isRecording: _isRecording,
            onStart: () => _startRecording('step1_orig'),
            onStop: _stopStepOneRecording,
            readyLabel: 'اضغط للتسجيل وسيب الباقي علينا',
            recordingLabel: 'اضغط للإيقاف وعكس الصوت',
          ),

          const SizedBox(height: 24),
        ],
      ),
    );
  }

  Widget _buildFilterChip(VoiceFilter filter, String label) {
    final isSelected = _selectedVoiceFilter == filter;
    return GestureDetector(
      onTap: () => setState(() => _selectedVoiceFilter = filter),
      child: Container(
        margin: const EdgeInsets.only(left: 8),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          color: isSelected ? AppColors.purple : Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isSelected ? AppColors.purpleDark : AppColors.borderClay,
            width: 1.5,
          ),
          boxShadow: [
            BoxShadow(
              color: isSelected ? AppColors.purple.withValues(alpha: 0.3) : const Color(0xFF2B2D38).withValues(alpha: 0.04),
              blurRadius: 6,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Text(
          label,
          style: TextStyle(
            color: isSelected ? Colors.white : AppColors.textPrimary,
            fontSize: 12,
            fontWeight: FontWeight.w900,
          ),
        ),
      ),
    );
  }

  // ==========================================
  // 2. PAGE 2: REVERSED AUDIO (التسجيل العكسي)
  // ==========================================
  Widget _buildPage2ReversedListen() {
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      child: Column(
        children: [
          const Text(
            'اسمع الطلاسم المعكوسة 🌀',
            textAlign: TextAlign.center,
            style: TextStyle(color: AppColors.textPrimary, fontSize: 24, fontWeight: FontWeight.w900),
          ),
          const SizedBox(height: 6),
          const Text(
            'ركز في النغمة ومطّة الحروف واستخدم أزرار التبطيء لحفظها!',
            textAlign: TextAlign.center,
            style: TextStyle(color: AppColors.textSecondary, fontSize: 13.5),
          ),

          const SizedBox(height: 16),

          // Retro Animated Cassette Deck in Reverse Mode!
          RetroCassetteDeck(
            mode: _isPlayingAudio ? CassetteMode.reversing : CassetteMode.idle,
            isReverse: true,
            label: 'SIDE B • طلاسم مقلوبة 🌀',
            subLabel: _isPlayingAudio ? 'FAST REWIND RUNNING ⏪' : 'TAPE READY • REVERSED',
          ),

          const SizedBox(height: 12),

          // Player card
          if (_reversedAudioPath != null)
            AudioPlayerCard(
              title: 'الطلاسم المعكوسة 🌀',
              subtitle: 'استخدم أزرار 0.5x أو 0.75x لتبطئة الصوت لسهولة الحفظ',
              audioPath: _reversedAudioPath!,
              accentColor: AppColors.secondary,
              leadingIcon: Icons.loop_rounded,
            ),

          const SizedBox(height: 16),

          // Pro-tip
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: _isTimeBombMode ? AppColors.coral : AppColors.yellowDark.withValues(alpha: 0.5),
                width: 1.5,
              ),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF2B2D38).withValues(alpha: 0.04),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Row(
              children: [
                Icon(
                  Icons.tips_and_updates_rounded,
                  color: _isTimeBombMode ? AppColors.coral : AppColors.yellowDark,
                  size: 22,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    _isTimeBombMode
                        ? '⚠️ انتبه: وضع قنبلة الوقت مفعّل! في الخطوة الجاية معاك 8 ثواني فقط للتسجيل!'
                        : 'كرر الطلاسم في سرك مرتين، وبعدين اضغط التالي عشان الشخص التاني يسجل تقليده!',
                    style: TextStyle(
                      color: _isTimeBombMode ? AppColors.coralDark : AppColors.textPrimary,
                      fontSize: 12.5,
                      fontWeight: _isTimeBombMode ? FontWeight.w900 : FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 20),

          // Tactile 3D Bouncy Next Button
          Bouncy3DButton(
            primaryColor: AppColors.primary,
            shadowColor: AppColors.primaryDark,
            onPressed: () {
              _audio.stop();
              setState(() => _step = 2); // Go to Page 3: Second Player Records
            },
            child: const Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  'التالي: التاني يسجل التقليد',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: Colors.white),
                ),
                SizedBox(width: 8),
                Icon(Icons.arrow_back_rounded, size: 22, color: Colors.white),
              ],
            ),
          ),

          const SizedBox(height: 24),
        ],
      ),
    );
  }

  // ==========================================
  // 3. PAGE 3: SECOND PLAYER RECORDS (التاني يسجل)
  // ==========================================
  Widget _buildPage3SecondPlayerRecord() {
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      child: Column(
        children: [
          const Text(
            'دور الشخص التاني يسجل! 🗣️',
            textAlign: TextAlign.center,
            style: TextStyle(color: AppColors.textPrimary, fontSize: 24, fontWeight: FontWeight.w900),
          ),
          const SizedBox(height: 6),
          const Text(
            'قلّد نفس أصوات الطلاسم الغريبة اللي سمعتها بالظبط بنفس النغمة',
            textAlign: TextAlign.center,
            style: TextStyle(color: AppColors.textSecondary, fontSize: 13.5),
          ),

          const SizedBox(height: 14),

          // Time Bomb Indicator if enabled!
          if (_isTimeBombMode)
            TimeBombIndicator(
              totalSeconds: 8,
              isRecording: _isRecording,
              onTimeOut: _onTimeBombExploded,
            ),

          const SizedBox(height: 10),

          // Retro Animated Cassette Deck
          RetroCassetteDeck(
            mode: _isRecording ? CassetteMode.recording : (_isPlayingAudio ? CassetteMode.playing : CassetteMode.idle),
            isReverse: false,
            amplitude: _currentAmplitude,
            label: 'SIDE C • تقليد الطلاسم 🗣️',
            subLabel: _isRecording ? 'CAPTURING MIMICRY 🔴' : 'MIMIC TAPE READY',
          ),

          const SizedBox(height: 14),

          // Waveform
          WaveformVisualizer(
            isRecording: _isRecording,
            isPlaying: false,
            currentAmplitude: _currentAmplitude,
            primaryColor: _isTimeBombMode ? AppColors.coral : AppColors.secondary,
            secondaryColor: AppColors.yellow,
            height: 65,
          ),

          const SizedBox(height: 20),

          // Glowing Orb Record button
          GlowingOrbButton(
            isRecording: _isRecording,
            onStart: () => _startRecording('step2_imit'),
            onStop: _stopStepThreeRecording,
            readyLabel: _isTimeBombMode ? 'سجل بسرعة قبل ما تنفجر القنبلة! 💣' : 'اضغط وسجل تقليدك للطلاسم',
            recordingLabel: 'اضغط للإيقاف وفك الشفرة',
          ),

          const SizedBox(height: 24),
        ],
      ),
    );
  }

  // =======================================================
  // 4. PAGE 4: RESULT & SEE THE REST (النتيجة واختيار الباقي)
  // =======================================================
  Widget _buildPage4ResultAndRest() {
    final score = _scoreResult;
    final ai = _aiResult;

    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Result Header Card (Playful Pop Edition)
          if (score != null)
            Container(
              padding: const EdgeInsets.all(22),
              decoration: BoxDecoration(
                color: score.isWin ? const Color(0xFFF2FBF0) : const Color(0xFFFFF2F2),
                borderRadius: BorderRadius.circular(26),
                border: Border.all(
                  color: score.isWin ? AppColors.primary : AppColors.coral,
                  width: 2.5,
                ),
                boxShadow: [
                  BoxShadow(
                    color: (score.isWin ? AppColors.primary : AppColors.coral).withValues(alpha: 0.12),
                    blurRadius: 18,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: Column(
                children: [
                  Text(score.emoji, style: const TextStyle(fontSize: 48)),
                  const SizedBox(height: 6),
                  Text(
                    score.title,
                    style: const TextStyle(color: AppColors.textPrimary, fontSize: 22, fontWeight: FontWeight.w900),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 5),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: score.isWin ? AppColors.primaryDark.withValues(alpha: 0.4) : AppColors.coralDark.withValues(alpha: 0.4),
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFF2B2D38).withValues(alpha: 0.04),
                          blurRadius: 4,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: Text(
                      'نسبة التطابق: ${score.percentage}%',
                      style: TextStyle(
                        color: score.isWin ? AppColors.primaryDark : AppColors.coralDark,
                        fontWeight: FontWeight.w900,
                        fontSize: 16,
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    score.comment,
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: AppColors.textSecondary, fontSize: 13.5),
                  ),
                ],
              ),
            ),

          const SizedBox(height: 14),

          // AI Auto-Transcription Result Box! 🤖
          if (ai != null)
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: ai.isAccurate ? AppColors.primary : AppColors.yellowDark,
                  width: 2,
                ),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF2B2D38).withValues(alpha: 0.04),
                    blurRadius: 10,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Text('🤖', style: TextStyle(fontSize: 22)),
                      const SizedBox(width: 8),
                      const Expanded(
                        child: Text(
                          'كاشف الذكاء الاصطناعي (AI)',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.w900, fontSize: 14),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                        decoration: BoxDecoration(
                          color: ai.isAccurate ? AppColors.primary.withValues(alpha: 0.15) : AppColors.yellow.withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          ai.isAccurate ? 'فهمها! 🎉' : 'مشوش 😂',
                          style: TextStyle(
                            color: ai.isAccurate ? AppColors.primaryDark : AppColors.yellowDark,
                            fontSize: 11,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'ما سمعه الـ AI: «${ai.transcribedText}»',
                    style: TextStyle(
                      color: ai.isAccurate ? AppColors.primaryDark : AppColors.coralDark,
                      fontWeight: FontWeight.w900,
                      fontSize: 15,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    ai.aiComment,
                    style: const TextStyle(color: AppColors.textSecondary, fontSize: 12),
                  ),
                ],
              ),
            ),

          const SizedBox(height: 14),

          // Retro Animated Master Cassette Deck
          RetroCassetteDeck(
            mode: _isPlayingAudio ? (_selectedExtraAudioIndex == 1 ? CassetteMode.reversing : CassetteMode.playing) : CassetteMode.idle,
            isReverse: _selectedExtraAudioIndex == 1,
            label: 'FINAL MASTER • فك الشفرة ✨',
            subLabel: _isPlayingAudio ? 'PLAYING MASTER RECORDING 🎶' : 'SHOWDOWN READY • 44.1kHz',
          ),

          const SizedBox(height: 12),

          // The Main Hero Audio: Reconstructed Result
          if (_reconstructedAudioPath != null)
            AudioPlayerCard(
              title: 'النتيجة بعد العكس (فك الشفرة) ✨',
              subtitle: 'صوت الشخص الثاني لما قلبناه.. هل رجعت الكلمة مفهومة؟',
              audioPath: _reconstructedAudioPath!,
              accentColor: AppColors.primary,
              leadingIcon: Icons.auto_awesome_rounded,
            ),

          const SizedBox(height: 14),

          // Tactile 3D Auto Video Export Button (Viral reels & TikTok)
          Bouncy3DButton(
            primaryColor: AppColors.coral,
            shadowColor: AppColors.coralDark,
            height: 54,
            onPressed: _openVideoStoryModal,
            child: const Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.movie_filter_rounded, color: Colors.white, size: 22),
                SizedBox(width: 8),
                Text(
                  'تصدير فيديو للريلز وتيك توك (9:16) 🎬🔥',
                  style: TextStyle(fontWeight: FontWeight.w900, fontSize: 15, color: Colors.white),
                ),
              ],
            ),
          ),

          const SizedBox(height: 10),

          // Save to Archive Button
          OutlinedButton.icon(
            onPressed: _isSavedToArchive ? null : _saveToLibrary,
            style: OutlinedButton.styleFrom(
              foregroundColor: _isSavedToArchive ? AppColors.primaryDark : AppColors.textPrimary,
              backgroundColor: Colors.white,
              side: BorderSide(
                color: _isSavedToArchive ? AppColors.primary : AppColors.borderClay,
                width: 1.8,
              ),
              padding: const EdgeInsets.symmetric(vertical: 13),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            ),
            icon: Icon(
              _isSavedToArchive ? Icons.check_circle_rounded : Icons.bookmark_add_rounded,
              size: 20,
              color: _isSavedToArchive ? AppColors.primaryDark : AppColors.secondary,
            ),
            label: Text(
              _isSavedToArchive ? 'تم الحفظ في أرشيفك بنجاح! 📁' : 'حفظ التحدي في أرشيفي 💾',
              style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 13.5),
            ),
          ),

          const SizedBox(height: 14),

          // Options to see & listen to the rest (اختيارات ان هو يشوف الباقي)
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: AppColors.borderClay, width: 2),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF2B2D38).withValues(alpha: 0.04),
                  blurRadius: 10,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(Icons.queue_music_rounded, color: AppColors.secondaryDark, size: 22),
                    SizedBox(width: 8),
                    Text(
                      'استماع لباقي التسجيلات 🎧',
                      style: TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.w900, fontSize: 14.5),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                const Text(
                  'اختر أي تسجيل للمقارنة والضحك على النتيجة:',
                  style: TextStyle(color: AppColors.textSecondary, fontSize: 12),
                ),
                const SizedBox(height: 12),

                // Choice Tabs
                Row(
                  children: [
                    _buildExtraChoiceTab(0, 'الأصل 🎙️'),
                    const SizedBox(width: 6),
                    _buildExtraChoiceTab(1, 'الطلاسم 🌀'),
                    const SizedBox(width: 6),
                    _buildExtraChoiceTab(2, 'التقليد 😂'),
                  ],
                ),

                const SizedBox(height: 12),

                // Dynamic Audio Player for the selected choice
                _buildSelectedExtraPlayer(),
              ],
            ),
          ),

          const SizedBox(height: 18),

          // Bottom Action Buttons with 3D Bouncy Feel
          Row(
            children: [
              Expanded(
                child: Bouncy3DButton(
                  primaryColor: AppColors.primary,
                  shadowColor: AppColors.primaryDark,
                  height: 52,
                  onPressed: _restartFlow,
                  child: const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.replay_rounded, color: Colors.white, size: 20),
                      SizedBox(width: 8),
                      Text('تحدي جديد 🔄', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 15, color: Colors.white)),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.borderClay, width: 2),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF2B2D38).withValues(alpha: 0.05),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: IconButton(
                  onPressed: _shareResult,
                  icon: const Icon(Icons.share_rounded, color: AppColors.textPrimary),
                  tooltip: 'مشاركة المقطع',
                ),
              ),
            ],
          ),

          const SizedBox(height: 24),
        ],
      ),
    );
  }

  Widget _buildExtraChoiceTab(int index, String label) {
    final isSelected = _selectedExtraAudioIndex == index;

    return Expanded(
      child: GestureDetector(
        onTap: () {
          _audio.stop();
          setState(() => _selectedExtraAudioIndex = index);
        },
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
            color: isSelected ? AppColors.secondary : AppColors.bgCardSubtle,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: isSelected ? AppColors.secondaryDark : AppColors.borderClay,
              width: 1.5,
            ),
          ),
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: isSelected ? Colors.white : AppColors.textPrimary,
              fontWeight: FontWeight.w900,
              fontSize: 12,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSelectedExtraPlayer() {
    switch (_selectedExtraAudioIndex) {
      case 0:
        if (_originalAudioPath != null) {
          return AudioPlayerCard(
            key: const ValueKey('orig_player'),
            title: 'الصوت الأصلي المسجل',
            subtitle: 'الجملة الأصلية قبل أي عكس',
            audioPath: _originalAudioPath!,
            accentColor: AppColors.secondary,
            leadingIcon: Icons.record_voice_over_rounded,
          );
        }
        break;
      case 1:
        if (_reversedAudioPath != null) {
          return AudioPlayerCard(
            key: const ValueKey('rev_player'),
            title: 'الطلاسم المعكوسة الأولى',
            subtitle: 'الصوت الأول مقلوب',
            audioPath: _reversedAudioPath!,
            accentColor: AppColors.purple,
            leadingIcon: Icons.loop_rounded,
          );
        }
        break;
      case 2:
        if (_imitationAudioPath != null) {
          return AudioPlayerCard(
            key: const ValueKey('imit_player'),
            title: 'تسجيل تقليد الطلاسم (للضحك)',
            subtitle: 'صوت الشخص الثاني وهو بيحاول يقلد الأصوات الغريبة',
            audioPath: _imitationAudioPath!,
            accentColor: AppColors.yellowDark,
            leadingIcon: Icons.sentiment_very_satisfied_rounded,
          );
        }
        break;
    }

    return const SizedBox();
  }
}
