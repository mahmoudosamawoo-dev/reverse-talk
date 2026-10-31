import 'dart:io';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import '../services/storage_service.dart';
import '../theme/app_theme.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool _sfx = true;
  bool _haptics = true;
  int _bombDuration = 8;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadSettings();
  }

  Future<void> _loadSettings() async {
    final sfx = await StorageService.isSfxEnabled();
    final haptics = await StorageService.isHapticsEnabled();
    final duration = await StorageService.getBombDuration();

    if (mounted) {
      setState(() {
        _sfx = sfx;
        _haptics = haptics;
        _bombDuration = duration;
        _isLoading = false;
      });
    }
  }

  Future<void> _clearCache() async {
    try {
      final tempDir = await getTemporaryDirectory();
      final files = tempDir.listSync();
      int count = 0;
      for (final f in files) {
        if (f is File && f.path.endsWith('.wav')) {
          f.deleteSync();
          count++;
        }
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('تم تنظيف الذاكرة المؤقتة وحذف $count ملف صوتي')),
        );
      }
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bgLight,
      appBar: AppBar(
        title: const Text(
          'الإعدادات ⚙️',
          style: TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.w900, fontSize: 18),
        ),
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: false,
      ),
      body: SafeArea(
        child: _isLoading
            ? const Center(child: CircularProgressIndicator(color: AppColors.primary))
            : ListView(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                children: [
                  _buildSectionHeader('الصوت والمؤثرات 🎧'),
                  _buildSwitchTile(
                    title: 'المؤثرات الصوتية (Sound Effects)',
                    subtitle: 'صوت البيب، الصافرة، وتأثير الـ Rewind',
                    value: _sfx,
                    onChanged: (val) {
                      setState(() => _sfx = val);
                      StorageService.setSfxEnabled(val);
                    },
                  ),
                  _buildSwitchTile(
                    title: 'الاهتزاز التفاعلي (Haptic Feedback)',
                    subtitle: 'اهتزاز خفيف للموبايل عند التسجيل والضغط',
                    value: _haptics,
                    onChanged: (val) {
                      setState(() => _haptics = val);
                      StorageService.setHapticsEnabled(val);
                    },
                  ),

                  const SizedBox(height: 20),

                  _buildSectionHeader('قنبلة الوقت 💣'),
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(22),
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
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'مدة العداد التنازلي للقنبلة',
                          style: TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.w900, fontSize: 14),
                        ),
                        const SizedBox(height: 4),
                        const Text(
                          'الوقت المتاح للشخص الثاني للتقليد قبل الانفجار',
                          style: TextStyle(color: AppColors.textSecondary, fontSize: 11.5),
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [5, 8, 12, 15].map((s) {
                            final isSelected = _bombDuration == s;
                            return Expanded(
                              child: GestureDetector(
                                onTap: () {
                                  setState(() => _bombDuration = s);
                                  StorageService.setBombDuration(s);
                                },
                                child: Container(
                                  margin: const EdgeInsets.symmetric(horizontal: 4),
                                  padding: const EdgeInsets.symmetric(vertical: 8),
                                  decoration: BoxDecoration(
                                    color: isSelected ? AppColors.coral : AppColors.bgCardSubtle,
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                      color: isSelected ? AppColors.coralDark : AppColors.borderClay,
                                      width: 1.5,
                                    ),
                                  ),
                                  child: Text(
                                    '$s ثواني',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      color: isSelected ? Colors.white : AppColors.textPrimary,
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w900,
                                    ),
                                  ),
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 20),

                  _buildSectionHeader('الذاكرة والتخزين 🧹'),
                  Container(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(color: AppColors.borderClay, width: 2),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFF2B2D38).withValues(alpha: 0.04),
                          blurRadius: 8,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: Material(
                      color: Colors.transparent,
                      borderRadius: BorderRadius.circular(22),
                      child: ListTile(
                        leading: const Icon(Icons.cleaning_services_rounded, color: AppColors.secondary),
                        title: const Text('تفريغ الذاكرة المؤقتة (Clear Cache)', style: TextStyle(color: AppColors.textPrimary, fontSize: 14, fontWeight: FontWeight.w900)),
                        subtitle: const Text('حذف التسجيلات المؤقتة لتوفير المساحة', style: TextStyle(color: AppColors.textSecondary, fontSize: 11.5)),
                        trailing: const Icon(Icons.arrow_forward_ios_rounded, color: AppColors.textMuted, size: 14),
                        onTap: _clearCache,
                      ),
                    ),
                  ),

                  const SizedBox(height: 20),

                  _buildSectionHeader('عن التطبيق ℹ️'),
                  Container(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(color: AppColors.borderClay, width: 2),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFF2B2D38).withValues(alpha: 0.04),
                          blurRadius: 8,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: Material(
                      color: Colors.transparent,
                      borderRadius: BorderRadius.circular(22),
                      child: Column(
                        children: [
                          const ListTile(
                            title: Text('إصدار التطبيق', style: TextStyle(color: AppColors.textPrimary, fontSize: 14, fontWeight: FontWeight.bold)),
                            trailing: Text('1.0.0 (Playful Pop)', style: TextStyle(color: AppColors.primaryDark, fontWeight: FontWeight.w900, fontSize: 12.5)),
                          ),
                          const Divider(color: AppColors.borderClay, height: 1),
                          ListTile(
                            title: const Text('تقييم التطبيق على المتجر ⭐', style: TextStyle(color: AppColors.textPrimary, fontSize: 14, fontWeight: FontWeight.bold)),
                            trailing: const Icon(Icons.arrow_forward_ios_rounded, color: AppColors.textMuted, size: 14),
                            onTap: () {},
                          ),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 30),
                ],
              ),
      ),
    );
  }

  Widget _buildSectionHeader(String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8, right: 4),
      child: Text(
        title,
        style: const TextStyle(color: AppColors.textPrimary, fontSize: 13.5, fontWeight: FontWeight.w900),
      ),
    );
  }

  Widget _buildSwitchTile({
    required String title,
    required String subtitle,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.borderClay, width: 2),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF2B2D38).withValues(alpha: 0.04),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(20),
        child: SwitchListTile(
          activeColor: AppColors.primary,
          title: Text(title, style: const TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.w900, fontSize: 14)),
          subtitle: Text(subtitle, style: const TextStyle(color: AppColors.textSecondary, fontSize: 11.5)),
          value: value,
          onChanged: onChanged,
        ),
      ),
    );
  }
}
