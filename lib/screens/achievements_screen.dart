import 'package:flutter/material.dart';
import '../services/storage_service.dart';
import '../theme/app_theme.dart';

class AchievementsScreen extends StatefulWidget {
  const AchievementsScreen({super.key});

  @override
  State<AchievementsScreen> createState() => _AchievementsScreenState();
}

class _AchievementsScreenState extends State<AchievementsScreen> {
  UserStats? _stats;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadStats();
  }

  Future<void> _loadStats() async {
    final s = await StorageService.getStats();
    if (mounted) {
      setState(() {
        _stats = s;
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bgLight,
      appBar: AppBar(
        title: const Text(
          'الإنجازات والرتب 🏆',
          style: TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.w900, fontSize: 18),
        ),
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: false,
      ),
      body: SafeArea(
        child: _isLoading
            ? const Center(child: CircularProgressIndicator(color: AppColors.primary))
            : SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _buildProfileBanner(),
                    const SizedBox(height: 20),
                    _buildStatsGrid(),
                    const SizedBox(height: 24),
                    const Text(
                      'أوسمة التحدي 🎖️',
                      style: TextStyle(color: AppColors.textPrimary, fontSize: 18, fontWeight: FontWeight.w900),
                    ),
                    const SizedBox(height: 12),
                    _buildBadgesList(),
                    const SizedBox(height: 24),
                  ],
                ),
              ),
      ),
    );
  }

  Widget _buildProfileBanner() {
    final s = _stats!;
    final nextLevelXp = s.level * 150;
    final currentLevelProgress = (s.xp % 150) / 150.0;

    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [AppColors.primary, AppColors.primaryLight],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(26),
        boxShadow: [
          BoxShadow(
            color: AppColors.primaryDark.withValues(alpha: 0.35),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                width: 64,
                height: 64,
                decoration: const BoxDecoration(
                  color: Colors.white24,
                  shape: BoxShape.circle,
                ),
                child: Center(
                  child: Text(
                    s.level >= 4 ? '👑' : s.level >= 3 ? '🧙‍♂️' : '🦁',
                    style: const TextStyle(fontSize: 34),
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      s.levelTitle,
                      style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w900),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'المستوى ${s.level} • ${s.xp} نقطة خبرة (XP)',
                      style: TextStyle(color: Colors.white.withValues(alpha: 0.9), fontSize: 12.5, fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: currentLevelProgress.clamp(0.05, 1.0),
              minHeight: 8,
              backgroundColor: Colors.white24,
              valueColor: const AlwaysStoppedAnimation<Color>(AppColors.yellow),
            ),
          ),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerLeft,
            child: Text(
              '${nextLevelXp - s.xp} XP للوصول للمستوى التالي',
              style: TextStyle(color: Colors.white.withValues(alpha: 0.85), fontSize: 11.5, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatsGrid() {
    final s = _stats!;
    return Row(
      children: [
        _buildStatCard('🎯 الجولات', '${s.totalGames}', AppColors.secondary),
        const SizedBox(width: 8),
        _buildStatCard('🏆 الفوز', '${s.totalWins}', AppColors.primary),
        const SizedBox(width: 8),
        _buildStatCard('🔥 أعلى سكور', '${s.highestScore}%', AppColors.yellowDark),
        const SizedBox(width: 8),
        _buildStatCard('💣 القنابل', '${s.bombsDefused}', AppColors.coral),
      ],
    );
  }

  Widget _buildStatCard(String label, String value, Color color) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: AppColors.borderClay, width: 2),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF2B2D38).withValues(alpha: 0.04),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          children: [
            Text(value, style: TextStyle(color: color, fontSize: 18, fontWeight: FontWeight.w900)),
            const SizedBox(height: 4),
            Text(
              label,
              style: const TextStyle(color: AppColors.textSecondary, fontSize: 11, fontWeight: FontWeight.bold),
              textAlign: TextAlign.center,
              maxLines: 1,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBadgesList() {
    final s = _stats!;

    final badges = [
      _BadgeData(
        title: 'أول خطوة 🎯',
        desc: 'سجل أول جولة تحدي في التطبيق',
        isUnlocked: s.totalGames >= 1,
        xpReward: 50,
      ),
      _BadgeData(
        title: 'عبقري الطلاسم 👑',
        desc: 'حقق نسبة تطابق صوتي 90% أو أعلى',
        isUnlocked: s.highestScore >= 90,
        xpReward: 150,
      ),
      _BadgeData(
        title: 'خبير تفكيك القنابل 💣',
        desc: 'فز بجولة في وضع قنبلة الوقت',
        isUnlocked: s.bombsDefused >= 1,
        xpReward: 100,
      ),
      _BadgeData(
        title: 'أسطورة التحدي ⚡',
        desc: 'العب 10 جولات كاملة مع أصحابك',
        isUnlocked: s.totalGames >= 10,
        xpReward: 200,
      ),
      _BadgeData(
        title: 'كاسر المستحيل 🚀',
        desc: 'حقق نسبة تطابق صوتي 95%+',
        isUnlocked: s.highestScore >= 95,
        xpReward: 300,
      ),
    ];

    return Column(
      children: badges.map((b) {
        return Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: b.isUnlocked ? AppColors.yellowDark.withValues(alpha: 0.5) : AppColors.borderClay,
              width: 1.8,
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
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: b.isUnlocked
                      ? AppColors.yellow.withValues(alpha: 0.2)
                      : AppColors.bgCardSubtle,
                  shape: BoxShape.circle,
                ),
                child: Center(
                  child: Icon(
                    b.isUnlocked ? Icons.verified_rounded : Icons.lock_outline_rounded,
                    color: b.isUnlocked ? AppColors.yellowDark : AppColors.textMuted,
                    size: 24,
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      b.title,
                      style: TextStyle(
                        color: b.isUnlocked ? AppColors.textPrimary : AppColors.textMuted,
                        fontWeight: FontWeight.w900,
                        fontSize: 14,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      b.desc,
                      style: const TextStyle(color: AppColors.textSecondary, fontSize: 11.5),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: AppColors.yellow.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  '+${b.xpReward} XP',
                  style: const TextStyle(color: AppColors.yellowDark, fontSize: 11.5, fontWeight: FontWeight.w900),
                ),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }
}

class _BadgeData {
  final String title;
  final String desc;
  final bool isUnlocked;
  final int xpReward;

  const _BadgeData({
    required this.title,
    required this.desc,
    required this.isUnlocked,
    required this.xpReward,
  });
}
