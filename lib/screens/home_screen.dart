import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../services/audio_manager.dart';
import '../services/storage_service.dart';
import '../theme/app_theme.dart';
import 'record_challenge_screen.dart';
import 'archive_projects_screen.dart';
import 'timer_blitz_screen.dart';
import 'party_challenge_screen.dart';
import 'voice_lab_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final AudioManager _audio = AudioManager();
  List<SavedChallenge> _challenges = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    final list = await StorageService.getSavedChallenges();
    if (mounted) {
      setState(() {
        _challenges = list;
        _isLoading = false;
      });
    }
  }

  void _openRecordScreenWithMode(String mode) async {
    HapticFeedback.heavyImpact();
    _audio.stop();
    Widget targetScreen;
    switch (mode) {
      case 'timer':
        targetScreen = const TimerBlitzScreen();
        break;
      case 'party':
        targetScreen = const PartyChallengeScreen();
        break;
      case 'effects':
        targetScreen = const VoiceLabScreen();
        break;
      case 'classic':
      default:
        targetScreen = const RecordChallengeScreen(gameMode: 'classic');
        break;
    }

    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (ctx) => targetScreen,
      ),
    );
    _loadData();
  }

  void _openArchiveScreen([String? modeFilter]) async {
    HapticFeedback.selectionClick();
    _audio.stop();
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (ctx) => ArchiveProjectsScreen(initialModeFilter: modeFilter),
      ),
    );
    _loadData();
  }

  @override
  void dispose() {
    _audio.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF1F5F9),
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [Color(0xFFF8FAFC), Color(0xFFE2E8F0)],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
        ),
        child: SafeArea(
          child: _isLoading
              ? const Center(
                  child: SizedBox(
                    width: 28,
                    height: 28,
                    child: CircularProgressIndicator(strokeWidth: 2.5, color: AppColors.classicPrimary),
                  ),
                )
              : Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // 1. GAME HEADER: CENTERED LOGO + ARCHIVE TROPHY VAULT BUTTON
                      Stack(
                        alignment: Alignment.center,
                        children: [
                          // Centered Game Logo
                          Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Container(
                                    padding: const EdgeInsets.all(5),
                                    decoration: BoxDecoration(
                                      color: AppColors.classicPrimary,
                                      borderRadius: BorderRadius.circular(10),
                                      boxShadow: const [
                                        BoxShadow(
                                          color: Color(0x334F46E5),
                                          blurRadius: 8,
                                          offset: Offset(0, 3),
                                        ),
                                      ],
                                    ),
                                    child: const Icon(
                                      Icons.sync_alt_rounded,
                                      color: Colors.white,
                                      size: 17,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  const Text(
                                    'بالعكس',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      color: AppColors.textPrimary,
                                      fontSize: 30,
                                      fontWeight: FontWeight.w900,
                                      letterSpacing: -0.8,
                                      shadows: [
                                        Shadow(
                                          color: Color(0x18000000),
                                          offset: Offset(0, 2),
                                          blurRadius: 4,
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 3),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(color: const Color(0xFFE2E8F0), width: 1.0),
                                  boxShadow: const [
                                    BoxShadow(
                                      color: Color(0x06000000),
                                      blurRadius: 4,
                                      offset: Offset(0, 1),
                                    ),
                                  ],
                                ),
                                child: const Text(
                                  'لعبة الكلام بالمقلوب',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: AppColors.textSecondary,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                          ),

                          // Archive Shortcut (Trophy Vault button)
                          PositionedDirectional(
                            start: 0,
                            child: GestureDetector(
                              onTap: () => _openArchiveScreen(),
                              behavior: HitTestBehavior.opaque,
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(18),
                                  border: Border.all(color: const Color(0xFFCBD5E1), width: 1.2),
                                  boxShadow: const [
                                    BoxShadow(
                                      color: Color(0x0E000000),
                                      blurRadius: 8,
                                      offset: Offset(0, 3),
                                    ),
                                  ],
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(Icons.history_rounded, size: 16, color: Color(0xFFF59E0B)),
                                    const SizedBox(width: 5),
                                    Text(
                                      '${_challenges.length}',
                                      style: const TextStyle(
                                        color: AppColors.textPrimary,
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),

                      // 2. THE 4 DISTINCT 3D GAME TILES IN A 2x2 GRID (TWO CARDS PER ROW)
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            // Row 1: Classic & Timer Blitz
                            Expanded(
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Expanded(
                                    child: _GameModeCard(
                                      mode: 'classic',
                                      title: 'تحدي كلاسيكي',
                                      badge: 'اللاعب 1 ضد 2',
                                      featureTag: 'تسجيل وعكس فوري',
                                      featureIcon: Icons.record_voice_over_rounded,
                                      description: 'سجّل كلمتك وهتتعكس طلاسم لصاحبك.. فك شفرتها براحتك.',
                                      icon: Icons.mic_rounded,
                                      buttonLabel: 'العب كلاسيكي',
                                      gradient: AppColors.classicGradient,
                                      shadowColor: AppColors.classicDark,
                                      onTap: () => _openRecordScreenWithMode('classic'),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: _GameModeCard(
                                      mode: 'timer',
                                      title: 'تحدي ضد الوقت',
                                      badge: 'مهلة 7 ثوانٍ',
                                      featureTag: 'بونص سرعة مضاعف',
                                      featureIcon: Icons.bolt_rounded,
                                      description: 'تحدي خاطف وتكتكة سريعة! لازم تلحق تقلد قبل ما العداد يصفر.',
                                      icon: Icons.timer_rounded,
                                      buttonLabel: 'العب ضد الوقت',
                                      gradient: AppColors.timerGradient,
                                      shadowColor: AppColors.timerDark,
                                      onTap: () => _openRecordScreenWithMode('timer'),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 12),

                            // Row 2: Party & Voice Effects
                            Expanded(
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Expanded(
                                    child: _GameModeCard(
                                      mode: 'party',
                                      title: 'تحدي الشلّة',
                                      badge: 'متعدد اللاعبين',
                                      featureTag: 'منصة تتويج الشلّة',
                                      featureIcon: Icons.military_tech_rounded,
                                      description: 'كلمة واحدة وكل أصحابك في القعدة ينافسوا على صدارة السكور!',
                                      icon: Icons.groups_rounded,
                                      buttonLabel: 'ابدأ دور الشلّة',
                                      gradient: AppColors.partyGradient,
                                      shadowColor: AppColors.partyDark,
                                      onTap: () => _openRecordScreenWithMode('party'),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: _GameModeCard(
                                      mode: 'effects',
                                      title: 'الطلاسم الفضائية',
                                      badge: 'نبرات ومؤثرات',
                                      featureTag: 'فلاتر صوتية ذكية',
                                      featureIcon: Icons.tune_rounded,
                                      description: 'اقلب الصوت مع مؤثرات الروبوت الفضائي والصدى والنبرات المضحكة.',
                                      icon: Icons.graphic_eq_rounded,
                                      buttonLabel: 'جرّب المؤثرات',
                                      gradient: AppColors.effectsGradient,
                                      shadowColor: AppColors.effectsDark,
                                      onTap: () => _openRecordScreenWithMode('effects'),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
        ),
      ),
    );
  }
}

/// 3D Tactile Arcade Game Tile with Press Physics & Saturated Gradients
class _GameModeCard extends StatefulWidget {
  final String mode;
  final String title;
  final String badge;
  final String featureTag;
  final IconData featureIcon;
  final String description;
  final IconData icon;
  final String buttonLabel;
  final LinearGradient gradient;
  final Color shadowColor;
  final VoidCallback onTap;

  const _GameModeCard({
    required this.mode,
    required this.title,
    required this.badge,
    required this.featureTag,
    required this.featureIcon,
    required this.description,
    required this.icon,
    required this.buttonLabel,
    required this.gradient,
    required this.shadowColor,
    required this.onTap,
  });

  @override
  State<_GameModeCard> createState() => _GameModeCardState();
}

class _GameModeCardState extends State<_GameModeCard> {
  bool _isPressed = false;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: (_) {
        setState(() => _isPressed = true);
        HapticFeedback.selectionClick();
      },
      onTapUp: (_) {
        setState(() => _isPressed = false);
        widget.onTap();
      },
      onTapCancel: () {
        setState(() => _isPressed = false);
      },
      behavior: HitTestBehavior.opaque,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 90),
        curve: Curves.easeOutCubic,
        margin: EdgeInsets.only(
          top: _isPressed ? 4.0 : 0.0,
          bottom: _isPressed ? 0.0 : 4.0,
        ),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          gradient: widget.gradient,
          borderRadius: BorderRadius.circular(22),
          boxShadow: [
            // 3D bottom bevel depth
            BoxShadow(
              color: widget.shadowColor,
              offset: Offset(0, _isPressed ? 1.0 : 5.0),
              blurRadius: 0,
            ),
            // Saturated color halo
            BoxShadow(
              color: widget.shadowColor.withAlpha(_isPressed ? 50 : 90),
              offset: Offset(0, _isPressed ? 4.0 : 10.0),
              blurRadius: _isPressed ? 8 : 16,
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Top Row: Translucent Icon Container + Translucent Badge Chip
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: Colors.white.withAlpha(50),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: Colors.white.withAlpha(85),
                      width: 1.5,
                    ),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x18000000),
                        offset: Offset(0, 2),
                        blurRadius: 4,
                      ),
                    ],
                  ),
                  child: Icon(widget.icon, color: Colors.white, size: 24),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.white.withAlpha(45),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: Colors.white.withAlpha(70),
                      width: 1.0,
                    ),
                  ),
                  child: Text(
                    widget.badge,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),

            // Game Mode Title
            Text(
              widget.title,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 17,
                fontWeight: FontWeight.w900,
                letterSpacing: -0.3,
                shadows: [
                  Shadow(
                    color: Color(0x35000000),
                    offset: Offset(0, 1.5),
                    blurRadius: 3,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 5),

            // Game Description
            Text(
              widget.description,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: Colors.white.withAlpha(225),
                fontSize: 11.5,
                fontWeight: FontWeight.w500,
                height: 1.3,
              ),
            ),
            const SizedBox(height: 8),

            // Mode Highlight Tag (eliminates dead space & highlights game mechanics)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: Colors.black.withAlpha(35),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(widget.featureIcon, size: 12, color: Colors.white.withAlpha(230)),
                  const SizedBox(width: 4),
                  Flexible(
                    child: Text(
                      widget.featureTag,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            const Spacer(),

            // Bottom Arcade CTA Button with Play Icon
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 8),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(13),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x22000000),
                    offset: Offset(0, 2),
                    blurRadius: 4,
                  ),
                ],
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.play_arrow_rounded,
                    size: 16,
                    color: widget.shadowColor,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    widget.buttonLabel,
                    style: TextStyle(
                      color: widget.shadowColor,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
