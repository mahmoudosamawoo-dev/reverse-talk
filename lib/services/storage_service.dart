import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';

class PlayerAttempt {
  final String playerName;
  final String imitationPath;
  final String reconstructedPath;
  final int score;

  const PlayerAttempt({
    required this.playerName,
    required this.imitationPath,
    required this.reconstructedPath,
    required this.score,
  });

  Map<String, dynamic> toJson() => {
        'playerName': playerName,
        'imitationPath': imitationPath,
        'reconstructedPath': reconstructedPath,
        'score': score,
      };

  factory PlayerAttempt.fromJson(Map<String, dynamic> json) => PlayerAttempt(
        playerName: json['playerName'] as String? ?? 'لاعب',
        imitationPath: json['imitationPath'] as String? ?? '',
        reconstructedPath: json['reconstructedPath'] as String? ?? '',
        score: json['score'] as int? ?? 0,
      );
}

class SavedChallenge {
  final String id;
  final String title;
  final String date;
  final String originalPath;
  final String reversedPath;
  final String reconstructedPath;
  final int score;
  final String aiText;
  final List<PlayerAttempt> attempts;
  final String mode; // 'classic', 'timer', 'party', 'effects'

  const SavedChallenge({
    required this.id,
    required this.title,
    required this.date,
    required this.originalPath,
    required this.reversedPath,
    required this.reconstructedPath,
    required this.score,
    required this.aiText,
    this.attempts = const [],
    this.mode = 'classic',
  });

  String get modeTitle {
    switch (mode) {
      case 'timer':
        return 'ضد الوقت';
      case 'party':
        return 'تحدي الشلّة';
      case 'effects':
        return 'مؤثرات صوتية';
      case 'classic':
      default:
        return 'كلاسيكي';
    }
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'date': date,
        'originalPath': originalPath,
        'reversedPath': reversedPath,
        'reconstructedPath': reconstructedPath,
        'score': score,
        'aiText': aiText,
        'attempts': attempts.map((e) => e.toJson()).toList(),
        'mode': mode,
      };

  factory SavedChallenge.fromJson(Map<String, dynamic> json) {
    final list = json['attempts'] as List?;
    final attempts = list != null
        ? list.map((e) => PlayerAttempt.fromJson(e as Map<String, dynamic>)).toList()
        : [
            PlayerAttempt(
              playerName: 'اللاعب 2',
              imitationPath: '',
              reconstructedPath: json['reconstructedPath'] as String? ?? '',
              score: json['score'] as int? ?? 0,
            ),
          ];

    return SavedChallenge(
      id: json['id'] as String,
      title: json['title'] as String,
      date: json['date'] as String,
      originalPath: json['originalPath'] as String,
      reversedPath: json['reversedPath'] as String,
      reconstructedPath: json['reconstructedPath'] as String,
      score: json['score'] as int,
      aiText: json['aiText'] as String,
      attempts: attempts,
      mode: json['mode'] as String? ?? 'classic',
    );
  }
}

class UserStats {
  final int xp;
  final int level;
  final int totalGames;
  final int totalWins;
  final int highestScore;
  final int bombsDefused;

  const UserStats({
    required this.xp,
    required this.level,
    required this.totalGames,
    required this.totalWins,
    required this.highestScore,
    required this.bombsDefused,
  });

  String get levelTitle {
    if (level >= 5) return 'أسطورة الطلاسم الأبدية';
    if (level >= 4) return 'ساحر النبرات العكسية';
    if (level >= 3) return 'حريف فك الشفرات';
    if (level >= 2) return 'لاعب محترف';
    return 'مبتدئ الطلاسم';
  }
}

class StorageService {
  static const String _keySaved = 'saved_challenges';
  static const String _keyXp = 'user_xp';
  static const String _keyGames = 'total_games';
  static const String _keyWins = 'total_wins';
  static const String _keyHighScore = 'high_score';
  static const String _keyBombs = 'bombs_defused';
  static const String _keySfx = 'settings_sfx';
  static const String _keyHaptics = 'settings_haptics';
  static const String _keyBombDuration = 'settings_bomb_duration';

  // --- Saved Challenges ---

  static Future<List<SavedChallenge>> getSavedChallenges() async {
    final prefs = await SharedPreferences.getInstance();
    final jsonStr = prefs.getString(_keySaved);
    if (jsonStr == null || jsonStr.isEmpty) return [];

    try {
      final List decoded = jsonDecode(jsonStr);
      return decoded.map((e) => SavedChallenge.fromJson(e as Map<String, dynamic>)).toList();
    } catch (_) {
      return [];
    }
  }

  static Future<void> saveChallenge(SavedChallenge item) async {
    final prefs = await SharedPreferences.getInstance();
    final list = await getSavedChallenges();
    list.insert(0, item);
    final encoded = jsonEncode(list.map((e) => e.toJson()).toList());
    await prefs.setString(_keySaved, encoded);
  }

  static Future<void> deleteChallenge(String id) async {
    final prefs = await SharedPreferences.getInstance();
    final list = await getSavedChallenges();
    list.removeWhere((e) => e.id == id);
    final encoded = jsonEncode(list.map((e) => e.toJson()).toList());
    await prefs.setString(_keySaved, encoded);
  }

  // --- Stats & Gamification ---

  static Future<UserStats> getStats() async {
    final prefs = await SharedPreferences.getInstance();
    final xp = prefs.getInt(_keyXp) ?? 50;
    final games = prefs.getInt(_keyGames) ?? 0;
    final wins = prefs.getInt(_keyWins) ?? 0;
    final highScore = prefs.getInt(_keyHighScore) ?? 0;
    final bombs = prefs.getInt(_keyBombs) ?? 0;

    final level = (xp ~/ 150) + 1;

    return UserStats(
      xp: xp,
      level: level,
      totalGames: games,
      totalWins: wins,
      highestScore: highScore,
      bombsDefused: bombs,
    );
  }

  static Future<void> recordGameResult({
    required int score,
    required bool isWin,
    required bool isTimeBomb,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final currentXp = prefs.getInt(_keyXp) ?? 50;
    final currentGames = prefs.getInt(_keyGames) ?? 0;
    final currentWins = prefs.getInt(_keyWins) ?? 0;
    final currentHigh = prefs.getInt(_keyHighScore) ?? 0;
    final currentBombs = prefs.getInt(_keyBombs) ?? 0;

    final gainedXp = isWin ? 50 + (score ~/ 2) : 20;

    await prefs.setInt(_keyXp, currentXp + gainedXp);
    await prefs.setInt(_keyGames, currentGames + 1);
    if (isWin) await prefs.setInt(_keyWins, currentWins + 1);
    if (score > currentHigh) await prefs.setInt(_keyHighScore, score);
    if (isTimeBomb && isWin) await prefs.setInt(_keyBombs, currentBombs + 1);
  }

  // --- Settings ---

  static Future<bool> isSfxEnabled() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_keySfx) ?? true;
  }

  static Future<void> setSfxEnabled(bool val) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_keySfx, val);
  }

  static Future<bool> isHapticsEnabled() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_keyHaptics) ?? true;
  }

  static Future<void> setHapticsEnabled(bool val) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_keyHaptics, val);
  }

  static Future<int> getBombDuration() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getInt(_keyBombDuration) ?? 8;
  }

  static Future<void> setBombDuration(int seconds) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_keyBombDuration, seconds);
  }
}
