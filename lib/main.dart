import 'dart:async';
import 'dart:ui';
import 'package:app_settings/app_settings.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'screens/game_screen.dart';
import 'screens/onboarding_screen.dart';
import 'services/admob_monetization.dart';
import 'services/audio_engine.dart';
import 'services/audio_manager.dart';
import 'services/monetization.dart';
import 'services/share_service.dart';
import 'services/stats.dart';
import 'theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  final prefs = await SharedPreferences.getInstance();
  runApp(ReverseTalkApp(prefs: prefs, monetization: AdMobMonetization(prefs)));
}

class ReverseTalkApp extends StatefulWidget {
  const ReverseTalkApp({
    super.key,
    required this.prefs,
    required this.monetization,
    this.engine,
    this.sharer,
    this.now,
    this.openSettings,
  });

  final SharedPreferences prefs;
  final Monetization monetization;

  /// Test seams. Null means the real device implementation.
  final AudioEngine? engine;
  final Sharer? sharer;
  final DateTime Function()? now;
  final Future<void> Function()? openSettings;

  @override
  State<ReverseTalkApp> createState() => _ReverseTalkAppState();
}

class _ReverseTalkAppState extends State<ReverseTalkApp> {
  static const _langKey = 'lang';
  static const _onboardedKey = 'onboarded';

  late String _lang = widget.prefs.getString(_langKey) ??
      (PlatformDispatcher.instance.locale.languageCode == 'ar' ? 'ar' : 'en');
  late final Stats _stats = Stats(widget.prefs);
  late final AudioEngine _engine = widget.engine ?? AudioManager();
  late bool _onboarded = widget.prefs.getBool(_onboardedKey) ?? false;

  @override
  void initState() {
    super.initState();
    // Consent, ATT and ads wait until onboarding is done, so a new player
    // sees the game first, not a permission prompt.
    if (_onboarded) unawaited(widget.monetization.start());
  }

  void _toggleLanguage() {
    setState(() => _lang = _lang == 'ar' ? 'en' : 'ar');
    widget.prefs.setString(_langKey, _lang);
  }

  void _completeOnboarding() {
    setState(() => _onboarded = true);
    unawaited(widget.monetization.start());
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      onGenerateTitle: (_) => _lang == 'ar' ? 'بالعكس' : 'Reverse Talk',
      debugShowCheckedModeBanner: false,
      themeMode: ThemeMode.system,
      theme: AppStyles.lightTheme,
      darkTheme: AppStyles.darkTheme,
      locale: Locale(_lang),
      supportedLocales: const [Locale('ar'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: _onboarded
          ? GameScreen(
              engine: _engine,
              sharer: widget.sharer ?? const SystemSharer(),
              stats: _stats,
              monetization: widget.monetization,
              now: widget.now ?? DateTime.now,
              openSettings: widget.openSettings ?? AppSettings.openAppSettings,
              onToggleLanguage: _toggleLanguage,
            )
          : OnboardingScreen(
              prefs: widget.prefs,
              onComplete: _completeOnboarding,
            ),
    );
  }
}
