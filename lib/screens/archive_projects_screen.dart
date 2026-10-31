import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:audioplayers/audioplayers.dart';
import '../services/audio_manager.dart';
import '../services/storage_service.dart';
import '../theme/app_theme.dart';
import 'record_challenge_screen.dart';
import 'timer_blitz_screen.dart';
import 'party_challenge_screen.dart';
import 'voice_lab_screen.dart';

class ArchiveProjectsScreen extends StatefulWidget {
  final String? initialModeFilter;

  const ArchiveProjectsScreen({
    super.key,
    this.initialModeFilter,
  });

  @override
  State<ArchiveProjectsScreen> createState() => _ArchiveProjectsScreenState();
}

class _ArchiveProjectsScreenState extends State<ArchiveProjectsScreen> {
  final AudioManager _audio = AudioManager();
  List<SavedChallenge> _projects = [];
  bool _isLoading = true;
  String _sortBy = 'recent'; // 'recent' or 'score'
  String _selectedMode = 'all'; // 'all', 'classic', 'timer', 'party', 'effects'

  @override
  void initState() {
    super.initState();
    if (widget.initialModeFilter != null) {
      _selectedMode = widget.initialModeFilter!;
    }
    _loadProjects();
  }

  Future<void> _loadProjects() async {
    final list = await StorageService.getSavedChallenges();
    if (mounted) {
      setState(() {
        _projects = list;
        _applySort();
        _isLoading = false;
      });
    }
  }

  void _applySort() {
    if (_sortBy == 'score') {
      _projects.sort((a, b) => b.score.compareTo(a.score));
    } else {
      _projects.sort((a, b) => (int.tryParse(b.id) ?? 0).compareTo(int.tryParse(a.id) ?? 0));
    }
  }

  List<SavedChallenge> get _filteredProjects {
    if (_selectedMode == 'all') return _projects;
    return _projects.where((p) => p.mode == _selectedMode).toList();
  }

  int _countForMode(String mode) {
    if (mode == 'all') return _projects.length;
    return _projects.where((p) => p.mode == mode).length;
  }

  Future<void> _deleteProject(String id) async {
    HapticFeedback.selectionClick();
    _audio.stop();
    await StorageService.deleteChallenge(id);
    await _loadProjects();
  }

  void _openChallengeDetail(SavedChallenge item) async {
    HapticFeedback.selectionClick();
    _audio.stop();
    if (!mounted) return;

    Widget targetScreen;
    switch (item.mode) {
      case 'timer':
        targetScreen = TimerBlitzScreen(initialChallenge: item);
        break;
      case 'party':
        targetScreen = PartyChallengeScreen(initialChallenge: item);
        break;
      case 'effects':
        targetScreen = VoiceLabScreen(initialChallenge: item);
        break;
      case 'classic':
      default:
        targetScreen = RecordChallengeScreen(
          gameMode: 'classic',
          initialStep: 3,
          initialChallenge: item,
        );
        break;
    }

    await Navigator.push(
      context,
      MaterialPageRoute(builder: (ctx) => targetScreen),
    );
    _loadProjects();
  }

  void _openNewRecord([String mode = 'classic']) async {
    HapticFeedback.selectionClick();
    _audio.stop();
    if (!mounted) return;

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
    _loadProjects();
  }

  @override
  void dispose() {
    _audio.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final displayedList = _filteredProjects;

    return Scaffold(
      backgroundColor: AppColors.bgLight,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildHeader(),
            _buildModeTabBar(),
            _buildSortBar(),
            Expanded(
              child: _isLoading
                  ? const Center(
                      child: SizedBox(
                        width: 24,
                        height: 24,
                        child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.textPrimary),
                      ),
                    )
                  : displayedList.isEmpty
                      ? _buildEmptyState()
                      : _buildProjectsList(displayedList),
            ),
          ],
        ),
      ),
    );
  }

  // --- HEADER ---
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
                  const Text(
                    'أرشيف الجولات',
                    style: TextStyle(
                      color: AppColors.textPrimary,
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 1),
                  Text(
                    '${_projects.length} جولة مسجلة بالأوضاع المختلفة',
                    style: const TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w400,
                    ),
                  ),
                ],
              ),
            ],
          ),
          GestureDetector(
            onTap: () => _openNewRecord(_selectedMode),
            behavior: HitTestBehavior.opaque,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
              decoration: BoxDecoration(
                color: AppColors.primary,
                borderRadius: BorderRadius.circular(20),
              ),
              child: const Row(
                children: [
                  Icon(Icons.add_rounded, size: 16, color: Colors.white),
                  SizedBox(width: 4),
                  Text(
                    'تحدي جديد',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w500,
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

  Color _getModeColor(String mode) {
    switch (mode) {
      case 'timer': return AppColors.timerPrimary;
      case 'party': return AppColors.partyPrimary;
      case 'effects': return AppColors.effectsPrimary;
      case 'classic':
      default: return AppColors.classicPrimary;
    }
  }

  // --- MODE TABS (Split By Game Mode) ---
  Widget _buildModeTabBar() {
    final modes = [
      {'key': 'all', 'label': 'الكل'},
      {'key': 'classic', 'label': 'كلاسيكي'},
      {'key': 'timer', 'label': 'ضد الوقت'},
      {'key': 'party', 'label': 'تحدي الشلّة'},
      {'key': 'effects', 'label': 'مؤثرات'},
    ];

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(bottom: BorderSide(color: AppColors.border, width: 0.6)),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: modes.map((m) {
            final key = m['key']!;
            final label = m['label']!;
            final isSelected = _selectedMode == key;
            final count = _countForMode(key);
            final modeColor = key == 'all' ? AppColors.primary : _getModeColor(key);

            return Padding(
              padding: const EdgeInsets.only(left: 8),
              child: GestureDetector(
                onTap: () {
                  HapticFeedback.selectionClick();
                  setState(() => _selectedMode = key);
                },
                behavior: HitTestBehavior.opaque,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 6.5),
                  decoration: BoxDecoration(
                    color: isSelected ? modeColor : AppColors.bgLight,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: isSelected ? modeColor : AppColors.border,
                      width: 1.0,
                    ),
                    boxShadow: isSelected
                        ? [
                            BoxShadow(
                              color: modeColor.withAlpha(70),
                              blurRadius: 8,
                              offset: const Offset(0, 3),
                            ),
                          ]
                        : null,
                  ),
                  child: Text(
                    '$label ($count)',
                    style: TextStyle(
                      color: isSelected ? Colors.white : AppColors.textPrimary,
                      fontSize: 12,
                      fontWeight: isSelected ? FontWeight.w800 : FontWeight.w500,
                    ),
                  ),
                ),
              ),
            );
          }).toList(),
        ),
      ),
    );
  }

  // --- SORT BAR ---
  Widget _buildSortBar() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            '${_filteredProjects.length} جولة معروضة',
            style: const TextStyle(
              color: AppColors.textSecondary,
              fontSize: 12,
              fontWeight: FontWeight.w400,
            ),
          ),
          Row(
            children: [
              _buildSortChip('recent', 'الأحدث'),
              const SizedBox(width: 6),
              _buildSortChip('score', 'أعلى سكور'),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSortChip(String key, String label) {
    final isSelected = _sortBy == key;
    return GestureDetector(
      onTap: () {
        HapticFeedback.selectionClick();
        setState(() {
          _sortBy = key;
          _applySort();
        });
      },
      behavior: HitTestBehavior.opaque,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: isSelected ? AppColors.primary : Colors.white,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: isSelected ? AppColors.primary : AppColors.border,
            width: 0.8,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: isSelected ? Colors.white : AppColors.textSecondary,
            fontSize: 11,
            fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
          ),
        ),
      ),
    );
  }

  // --- EMPTY STATE ---
  Widget _buildEmptyState() {
    String emptyMessage;
    if (_selectedMode == 'timer') {
      emptyMessage = 'لسه مالعبتوش في مود ضد الوقت!';
    } else if (_selectedMode == 'party') {
      emptyMessage = 'لسه مالعبتوش جولات في مود الشلّة!';
    } else if (_selectedMode == 'effects') {
      emptyMessage = 'لسه مالعبتوش جولات في مود المؤثرات!';
    } else {
      emptyMessage = 'لسه مالعبتوش ولا جولة في الأرشيف!';
    }

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 60,
              height: 60,
              decoration: BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
                border: Border.all(color: AppColors.border, width: 1),
              ),
              child: const Icon(Icons.graphic_eq_rounded, color: AppColors.textMuted, size: 28),
            ),
            const SizedBox(height: 16),
            Text(
              emptyMessage,
              style: const TextStyle(
                color: AppColors.textPrimary,
                fontSize: 16,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 6),
            const Text(
              'سجّلوا أول جولة في هذا المود واستمتعوا بالضحك والمقارنة!',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: AppColors.textSecondary,
                fontSize: 13,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 20),
            GestureDetector(
              onTap: () => _openNewRecord(_selectedMode),
              behavior: HitTestBehavior.opaque,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                decoration: BoxDecoration(
                  color: _getModeColor(_selectedMode),
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: [
                    BoxShadow(
                      color: _getModeColor(_selectedMode).withOpacity(0.4),
                      offset: const Offset(0, 4),
                      blurRadius: 0,
                    ),
                  ],
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.play_arrow_rounded, color: Colors.white, size: 20),
                    SizedBox(width: 6),
                    Text(
                      'العب جولة الآن',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.2,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // --- PROJECTS LIST ---
  Widget _buildProjectsList(List<SavedChallenge> list) {
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(20, 6, 20, 24),
      itemCount: list.length,
      separatorBuilder: (context, index) => const SizedBox(height: 14),
      itemBuilder: (ctx, i) {
        final item = list[i];
        final modeColor = _getModeColor(item.mode);
        final isHighScore = item.score >= 85;
        final isGoodScore = item.score >= 70;

        return GestureDetector(
          onTap: () => _openChallengeDetail(item),
          behavior: HitTestBehavior.opaque,
          child: Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: modeColor.withOpacity(0.25), width: 1.5),
              boxShadow: [
                BoxShadow(
                  color: modeColor.withOpacity(0.16),
                  offset: const Offset(0, 4),
                  blurRadius: 0,
                ),
                BoxShadow(
                  color: Colors.black.withOpacity(0.04),
                  blurRadius: 10,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Card Top: Title, Date, Mode Badge, Score & Delete
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Flexible(
                                child: Text(
                                  item.title,
                                  style: const TextStyle(
                                    color: AppColors.textPrimary,
                                    fontSize: 16.5,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: -0.2,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              const SizedBox(width: 8),
                              // Mode Tag Badge
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                                decoration: BoxDecoration(
                                  color: modeColor.withOpacity(0.12),
                                  borderRadius: BorderRadius.circular(9),
                                  border: Border.all(color: modeColor.withOpacity(0.3), width: 1),
                                ),
                                child: Text(
                                  item.modeTitle,
                                  style: TextStyle(
                                    color: modeColor,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            item.date,
                            style: const TextStyle(
                              color: AppColors.textSecondary,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Row(
                      children: [
                        // Score pill - Arcade Trophy Style
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
                          decoration: BoxDecoration(
                            gradient: isHighScore
                                ? const LinearGradient(
                                    colors: [Color(0xFFFEF3C7), Color(0xFFFDE68A)],
                                  )
                                : isGoodScore
                                    ? LinearGradient(
                                        colors: [modeColor.withOpacity(0.12), modeColor.withOpacity(0.2)],
                                      )
                                    : null,
                            color: (!isHighScore && !isGoodScore) ? AppColors.bgLight : null,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: isHighScore
                                  ? const Color(0xFFF59E0B)
                                  : isGoodScore
                                      ? modeColor.withOpacity(0.4)
                                      : AppColors.border,
                              width: 1.2,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                isHighScore ? Icons.emoji_events_rounded : Icons.star_rounded,
                                size: 14,
                                color: isHighScore
                                    ? const Color(0xFFB45309)
                                    : isGoodScore
                                        ? modeColor
                                        : AppColors.textMuted,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                '${isHighScore ? 'أسطوري ' : ''}تطابق ${item.score}%',
                                style: TextStyle(
                                  color: isHighScore
                                      ? const Color(0xFF92400E)
                                      : isGoodScore
                                          ? modeColor
                                          : AppColors.textPrimary,
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 6),
                        GestureDetector(
                          onTap: () => _deleteProject(item.id),
                          behavior: HitTestBehavior.opaque,
                          child: Container(
                            padding: const EdgeInsets.all(5),
                            decoration: BoxDecoration(
                              color: AppColors.bgLight,
                              shape: BoxShape.circle,
                              border: Border.all(color: AppColors.border.withOpacity(0.6), width: 0.8),
                            ),
                            child: const Icon(Icons.close_rounded, size: 16, color: AppColors.textMuted),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 14),

                // Card Footer: Tap to open whole project
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                  decoration: BoxDecoration(
                    color: modeColor.withOpacity(0.08),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: modeColor.withOpacity(0.18), width: 1),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Row(
                          children: [
                            Icon(Icons.graphic_eq_rounded, size: 17, color: modeColor),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                item.attempts.length > 1
                                    ? '${item.attempts.length} محاولات للشلّة · اسمع وقارن'
                                    : '3 تسجيلات · اسمع وقارن الأصوات',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: modeColor.withOpacity(0.95),
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'فتح التحدي',
                            style: TextStyle(
                              color: modeColor,
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(width: 4),
                          Icon(Icons.arrow_back_ios_new_rounded, size: 12, color: modeColor),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
