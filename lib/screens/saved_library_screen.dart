import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import '../services/storage_service.dart';
import '../theme/app_theme.dart';
import '../widgets/audio_player_card.dart';
import '../widgets/bouncy_3d_button.dart';
import 'challenge_flow_screen.dart';

class SavedLibraryScreen extends StatefulWidget {
  const SavedLibraryScreen({super.key});

  @override
  State<SavedLibraryScreen> createState() => _SavedLibraryScreenState();
}

class _SavedLibraryScreenState extends State<SavedLibraryScreen> {
  List<SavedChallenge> _items = [];
  bool _isLoading = true;
  String? _expandedItemId;

  @override
  void initState() {
    super.initState();
    _loadItems();
  }

  Future<void> _loadItems() async {
    final list = await StorageService.getSavedChallenges();
    if (mounted) {
      setState(() {
        _items = list;
        _isLoading = false;
      });
    }
  }

  Future<void> _deleteItem(String id) async {
    await StorageService.deleteChallenge(id);
    await _loadItems();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تم حذف التسجيل من الأرشيف')),
      );
    }
  }

  Future<void> _shareItem(SavedChallenge item) async {
    try {
      await Share.shareXFiles(
        [XFile(item.reconstructedPath)],
        text: 'استمع لتحدي "${item.title}" في تطبيق بالعكس! نسبة التطابق: ${item.score}% 🎙️',
      );
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bgLight,
      appBar: AppBar(
        title: const Text(
          'أرشيف التسجيلات المحفوظة 📁',
          style: TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.w900, fontSize: 18),
        ),
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: false,
      ),
      body: SafeArea(
        child: _isLoading
            ? const Center(child: CircularProgressIndicator(color: AppColors.secondary))
            : _items.isEmpty
                ? _buildEmptyState()
                : _buildList(),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(28),
              decoration: BoxDecoration(
                color: AppColors.secondary.withValues(alpha: 0.14),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.folder_open_rounded, color: AppColors.secondary, size: 54),
            ),
            const SizedBox(height: 20),
            const Text(
              'أرشيفك فاضي حالياً! 📭',
              style: TextStyle(color: AppColors.textPrimary, fontSize: 20, fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 8),
            const Text(
              'لما تلعب جولة مع أصحابك وتطلع النتيجة مضحكة أو أسطورية، اضغط زر "حفظ في أرشيفي" عشان تلاقيها هنا في أي وقت!',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.textSecondary, fontSize: 13.5, height: 1.4),
            ),
            const SizedBox(height: 24),
            Bouncy3DButton(
              primaryColor: AppColors.primary,
              shadowColor: AppColors.primaryDark,
              height: 52,
              width: 220,
              isFullWidth: false,
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const ChallengeFlowScreen()),
                ).then((_) => _loadItems());
              },
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.play_arrow_rounded, color: Colors.white, size: 24),
                  SizedBox(width: 6),
                  Text(
                    'العب أول تحدي الآن 🚀',
                    style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 14),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildList() {
    return ListView.builder(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      itemCount: _items.length,
      itemBuilder: (context, index) {
        final item = _items[index];
        final isExpanded = _expandedItemId == item.id;
        final isHigh = item.score >= 80;

        return Container(
          margin: const EdgeInsets.only(bottom: 14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(
              color: isExpanded ? AppColors.secondary : AppColors.borderClay,
              width: 2,
            ),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF2B2D38).withValues(alpha: 0.05),
                blurRadius: 10,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: Material(
            color: Colors.transparent,
            borderRadius: BorderRadius.circular(22),
            child: Column(
              children: [
                ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  leading: CircleAvatar(
                    backgroundColor: isHigh
                        ? AppColors.primary.withValues(alpha: 0.15)
                        : AppColors.yellow.withValues(alpha: 0.2),
                    child: Text(
                      '${item.score}%',
                      style: TextStyle(
                        color: isHigh ? AppColors.primaryDark : AppColors.yellowDark,
                        fontWeight: FontWeight.w900,
                        fontSize: 12.5,
                      ),
                    ),
                  ),
                  title: Text(
                    item.title,
                    style: const TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.w900, fontSize: 15),
                  ),
                  subtitle: Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      '${item.date} • ${item.aiText}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: AppColors.textSecondary, fontSize: 11.5),
                    ),
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        icon: const Icon(Icons.share_rounded, color: AppColors.textSecondary, size: 20),
                        onPressed: () => _shareItem(item),
                      ),
                      IconButton(
                        icon: const Icon(Icons.delete_outline_rounded, color: AppColors.coral, size: 20),
                        onPressed: () => _deleteItem(item.id),
                      ),
                      Icon(
                        isExpanded ? Icons.keyboard_arrow_up_rounded : Icons.keyboard_arrow_down_rounded,
                        color: AppColors.textMuted,
                      ),
                    ],
                  ),
                  onTap: () {
                    setState(() {
                      _expandedItemId = isExpanded ? null : item.id;
                    });
                  },
                ),

                if (isExpanded)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
                    child: Column(
                      children: [
                        const Divider(color: AppColors.borderClay),
                        AudioPlayerCard(
                          title: 'النتيجة بعد العكس ✨',
                          subtitle: 'صوت التقليد لما فكينا شفرته',
                          audioPath: item.reconstructedPath,
                          accentColor: AppColors.primary,
                          leadingIcon: Icons.auto_awesome_rounded,
                        ),
                        const SizedBox(height: 8),
                        AudioPlayerCard(
                          title: 'الصوت الأصلي 🎙️',
                          subtitle: 'الجملة قبل العكس',
                          audioPath: item.originalPath,
                          accentColor: AppColors.secondary,
                          leadingIcon: Icons.record_voice_over_rounded,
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
