import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class AppColors {
  // Vibrant Game Canvas
  static const Color bgLight = Color(0xFFF3F5FA);
  static const Color bgCanvasAlt = Color(0xFFEAEFF7);
  static const Color bgCard = Color(0xFFFFFFFF);
  static const Color bgCardSubtle = Color(0xFFF8FAFC);
  static const Color border = Color(0xFFE2E8F0);
  static const Color borderClay = border;

  // Game Mode Signature Themes
  // 1. Classic (Royal Electric Indigo)
  static const Color classicPrimary = Color(0xFF4F46E5);
  static const Color classicLight = Color(0xFF6366F1);
  static const Color classicDark = Color(0xFF3730A3);

  // 2. Timer Blitz (Adrenaline Flame)
  static const Color timerPrimary = Color(0xFFEA580C);
  static const Color timerLight = Color(0xFFFF6B4A);
  static const Color timerDark = Color(0xFFC2410C);

  // 3. Party Challenge (Festive Emerald / Mint)
  static const Color partyPrimary = Color(0xFF059669);
  static const Color partyLight = Color(0xFF10B981);
  static const Color partyDark = Color(0xFF047857);

  // 4. Voice Lab / Alien FX (Cosmic Magenta / Purple)
  static const Color effectsPrimary = Color(0xFF9333EA);
  static const Color effectsLight = Color(0xFFC026D3);
  static const Color effectsDark = Color(0xFF7E22CE);

  // Core Brand & Studio Accents
  static const Color primary = Color(0xFF1E293B); // Deep Navy Slate
  static const Color primaryLight = Color(0xFF334155);
  static const Color primaryDark = Color(0xFF0F172A);

  static const Color recordRed = Color(0xFFEF4444); // Game Record Red
  static const Color coral = recordRed;
  static const Color coralDark = Color(0xFFDC2626);

  static const Color secondary = classicLight;
  static const Color secondaryDark = classicDark;
  static const Color secondaryLight = Color(0xFF818CF8);

  static const Color yellow = Color(0xFFF59E0B);
  static const Color yellowDark = Color(0xFFD97706);
  static const Color yellowLight = Color(0xFFFBBF24);

  static const Color purple = effectsPrimary;
  static const Color purpleDark = effectsDark;
  static const Color pink = Color(0xFFEC4899);

  // High-legibility Game Typography
  static const Color textPrimary = Color(0xFF0F172A);
  static const Color textSecondary = Color(0xFF475569);
  static const Color textMuted = Color(0xFF94A3B8);

  // Rich Game Gradients
  static const LinearGradient classicGradient = LinearGradient(
    colors: [Color(0xFF6366F1), Color(0xFF4338CA)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient timerGradient = LinearGradient(
    colors: [Color(0xFFFF6B4A), Color(0xFFEA580C)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient partyGradient = LinearGradient(
    colors: [Color(0xFF10B981), Color(0xFF059669)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient effectsGradient = LinearGradient(
    colors: [Color(0xFFD946EF), Color(0xFF7E22CE)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient subtleGradient = LinearGradient(
    colors: [Color(0xFFFFFFFF), Color(0xFFF1F5F9)],
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
  );

  static const LinearGradient greenGradient = partyGradient;
  static const LinearGradient blueGradient = classicGradient;
  static const LinearGradient sunsetGradient = timerGradient;
  static const LinearGradient coralGradient = timerGradient;
  static const LinearGradient purpleGradient = effectsGradient;
  static const LinearGradient primaryGradient = classicGradient;
  static const LinearGradient cyanGradient = partyGradient;
  static const LinearGradient amberGradient = timerGradient;
  static const LinearGradient emeraldGradient = partyGradient;

  // Legacy aliases
  static const Color crimson = coral;
  static const Color amber = yellow;
  static const Color emerald = partyPrimary;
  static const Color bgDark = Color(0xFF0F172A);
}

class AppStyles {
  /// Clean, flat minimalist card with subtle 1px border
  static BoxDecoration minimalCard({
    Color? bgColor,
    Color? borderColor,
    double radius = 16,
    double borderWidth = 1.0,
  }) {
    return BoxDecoration(
      color: bgColor ?? AppColors.bgCard,
      borderRadius: BorderRadius.circular(radius),
      border: Border.all(
        color: borderColor ?? AppColors.border,
        width: borderWidth,
      ),
      boxShadow: const [
        BoxShadow(
          color: Color(0x05000000),
          blurRadius: 8,
          offset: Offset(0, 2),
        ),
      ],
    );
  }

  static BoxDecoration clayCard({
    Color? bgColor,
    Color? borderColor,
    double radius = 16,
    double borderWidth = 1.0,
    bool pressed = false,
  }) {
    return minimalCard(
      bgColor: bgColor,
      borderColor: borderColor,
      radius: radius,
      borderWidth: borderWidth,
    );
  }

  static BoxDecoration glassCard({
    Color? bgColor,
    Color? borderColor,
    double radius = 16,
    bool glow = false,
    Color? glowColor,
  }) {
    return minimalCard(
      bgColor: bgColor,
      borderColor: borderColor,
      radius: radius,
    );
  }

  static ThemeData get lightTheme {
    return ThemeData(
      brightness: Brightness.light,
      scaffoldBackgroundColor: AppColors.bgLight,
      colorScheme: const ColorScheme.light(
        primary: AppColors.primary,
        secondary: AppColors.secondary,
        surface: AppColors.bgCard,
        error: AppColors.recordRed,
      ),
      textTheme: GoogleFonts.cairoTextTheme().apply(
        bodyColor: AppColors.textPrimary,
        displayColor: AppColors.textPrimary,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        iconTheme: IconThemeData(color: AppColors.textPrimary),
        titleTextStyle: TextStyle(
          color: AppColors.textPrimary,
          fontSize: 16,
          fontWeight: FontWeight.w600,
          fontFamily: 'Cairo',
        ),
      ),
      useMaterial3: true,
    );
  }

  static ThemeData get darkTheme => lightTheme;
}
