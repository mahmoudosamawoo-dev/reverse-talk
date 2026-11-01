import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reverse_talk/main.dart';
import 'package:reverse_talk/models/phrases.dart';
import 'package:reverse_talk/services/audio_engine.dart';
import 'package:reverse_talk/services/monetization.dart';
import 'package:reverse_talk/services/scoring_service.dart';
import 'package:reverse_talk/services/share_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

class FakeEngine implements AudioEngine {
  bool permission = true;
  bool failScore = false;
  bool failStart = false;
  final played = <String>[];
  final cues = <Cue>[];
  final _done = StreamController<void>.broadcast();
  int _n = 0;

  @override
  Future<bool> hasPermission() async => permission;
  @override
  Future<void> startRecording(String key) async {
    if (failStart) throw StateError('mic busy');
  }

  @override
  Future<String?> stopRecording() async => 'take${_n++}.wav';
  @override
  Future<String> reverse(String path, String key) async => '$path.$key';
  @override
  Future<void> play(String path, {double speed = 1.0}) async =>
      played.add('$path@$speed');
  @override
  Future<void> setSpeed(double speed) async {}
  @override
  Future<void> stop() async {}
  @override
  Stream<void> get onPlaybackFinished => _done.stream;
  @override
  Future<void> cue(Cue cue) async => cues.add(cue);
  @override
  Future<ScoreResult> score(String a, String b) async {
    if (failScore) throw const FormatException('bad');
    return const ScoreResult(percentage: 91, grade: Grade.genius);
  }
}

class FakeSharer implements Sharer {
  List<String>? files;
  String? text;
  @override
  Future<void> share(
      {required List<String> files, required String text, Rect? origin}) async {
    this.files = files;
    this.text = text;
  }
}

class FakeMonetization extends Monetization {
  FakeMonetization(super.prefs, {super.now});

  int interstitials = 0;
  bool rewardAvailable = true;
  bool storeOpens = true;
  int buys = 0;

  @override
  String? get proPrice => 'EGP 149.99';
  @override
  Future<void> start() async {}
  @override
  Future<void> showInterstitial() async => interstitials++;
  @override
  Future<bool> showRewarded() async => rewardAvailable;
  @override
  Future<bool> buyPro() async {
    buys++;
    return storeOpens;
  }

  @override
  Future<void> restore() async {}
}

final recordButton = find.byKey(const ValueKey('record-button'));

class Harness {
  Harness(this.prefs);

  final SharedPreferences prefs;
  final engine = FakeEngine();
  final sharer = FakeSharer();
  late final money = FakeMonetization(prefs, now: () => clock);
  int settingsOpened = 0;
  DateTime clock = DateTime(2026);

  static Future<Harness> create(
      {String lang = 'ar', Map<String, Object> extra = const {}}) async {
    SharedPreferences.setMockInitialValues(
        {'lang': lang, 'onboarded': true, ...extra});
    return Harness(await SharedPreferences.getInstance());
  }

  Widget app() => ReverseTalkApp(
        key: UniqueKey(),
        prefs: prefs,
        monetization: money,
        engine: engine,
        sharer: sharer,
        now: () => clock,
        openSettings: () async => settingsOpened++,
      );

  Future<void> record(WidgetTester t, Duration d) async {
    await t.tap(recordButton);
    await t.pump();
    clock = clock.add(d);
    await t.pump(const Duration(milliseconds: 300));
    await t.tap(recordButton);
    await t.pumpAndSettle();
  }
}

void main() {
  testWidgets('full loop in Arabic: record, copy, result, share, new round',
      (t) async {
    final h = await Harness.create();
    await t.pumpWidget(h.app());
    expect(find.text('قول أي جملة'), findsOneWidget);
    expect(find.text('من الأول'), findsNothing);
    expect(Directionality.of(t.element(find.text('قول أي جملة'))),
        TextDirection.rtl);

    await h.record(t, const Duration(seconds: 2));
    expect(find.text('اسمع وقلّد'), findsOneWidget);
    expect(h.engine.cues, [Cue.start, Cue.stop]);

    await t.tap(find.bySemanticsLabel('سرعة عادية'));
    await t.pump();
    await t.tap(find.text('الصوت المعكوس'));
    await t.pump();
    expect(h.engine.played.last, 'take0.wav.rev@0.7');

    await h.record(t, const Duration(seconds: 2));
    expect(find.text('91%'), findsOneWidget);
    expect(find.text('عبقري'), findsOneWidget);
    expect(h.engine.cues.last, Cue.success);
    expect(find.text('رقم قياسي جديد'), findsNothing);

    await t.tap(find.bySemanticsLabel('شارك'));
    await t.pump();
    expect(h.sharer.files, ['take0.wav', 'take1.wav.recon']);
    expect(h.sharer.text, contains('91%'));

    await t.tap(find.text('جولة جديدة'));
    await t.pumpAndSettle();
    expect(find.text('قول أي جملة'), findsOneWidget);
    expect(find.text('جولة واحدة · أعلى نتيجة 91%'), findsOneWidget);
  });

  testWidgets('English mode is LTR with English copy', (t) async {
    final h = await Harness.create(lang: 'en');
    await t.pumpWidget(h.app());
    expect(find.text('Say anything'), findsOneWidget);
    expect(Directionality.of(t.element(find.text('Say anything'))),
        TextDirection.ltr);
    await h.record(t, const Duration(seconds: 2));
    expect(find.text('Listen and copy'), findsOneWidget);
    await h.record(t, const Duration(seconds: 2));
    expect(find.text('Genius'), findsOneWidget);
  });

  testWidgets('language toggle switches copy and is remembered', (t) async {
    final h = await Harness.create();
    await t.pumpWidget(h.app());
    await t.tap(find.text('English'));
    await t.pumpAndSettle();
    expect(find.text('Say anything'), findsOneWidget);
    expect(h.prefs.getString('lang'), 'en');
    await t.tap(find.text('عربي'));
    await t.pumpAndSettle();
    expect(find.text('قول أي جملة'), findsOneWidget);
    expect(h.prefs.getString('lang'), 'ar');
  });

  for (final lang in ['ar', 'en']) {
    testWidgets('suggestions come from the $lang list', (t) async {
      final h = await Harness.create(lang: lang);
      await t.pumpWidget(h.app());
      await t.tap(find.text(lang == 'ar' ? 'اقترح جملة' : 'Suggest a phrase'));
      await t.pumpAndSettle();
      final list = phrasesFor(arabic: lang == 'ar');
      final shown = list.where((s) =>
          find.text(lang == 'ar' ? '«$s»' : '“$s”').evaluate().isNotEmpty);
      expect(shown.length, 1);
      expect(find.text(lang == 'ar' ? 'جملة تانية' : 'Another one'),
          findsOneWidget);
    });
  }

  testWidgets('new best is flagged against an earlier best', (t) async {
    final h = await Harness.create(extra: {'rounds': 3, 'best': 60});
    await t.pumpWidget(h.app());
    expect(find.text('3 جولات · أعلى نتيجة 60%'), findsOneWidget);
    await h.record(t, const Duration(seconds: 2));
    await h.record(t, const Duration(seconds: 2));
    expect(find.text('رقم قياسي جديد'), findsOneWidget);
    expect(h.prefs.getInt('best'), 91);
    expect(h.prefs.getInt('rounds'), 4);
  });

  testWidgets('too-short take is rejected and stays on stage', (t) async {
    final h = await Harness.create();
    await t.pumpWidget(h.app());
    await h.record(t, const Duration(milliseconds: 300));
    expect(find.text('قول أي جملة'), findsOneWidget);
    expect(find.text('قصير أوي، سجّل تاني'), findsOneWidget);
  });

  testWidgets('scoring failure offers retry and never shows a score',
      (t) async {
    final h = await Harness.create()..engine.failScore = true;
    await t.pumpWidget(h.app());
    await h.record(t, const Duration(seconds: 2));
    await h.record(t, const Duration(seconds: 2));
    expect(find.text('ما قدرناش نقرأ التسجيل'), findsOneWidget);
    expect(find.text('حاول تاني'), findsOneWidget);
    expect(find.textContaining('%'), findsNothing);
    expect(h.prefs.getInt('rounds'), isNull);
  });

  testWidgets('busy mic shows a retry that works once the mic frees up',
      (t) async {
    final h = await Harness.create()..engine.failStart = true;
    await t.pumpWidget(h.app());
    await t.tap(recordButton);
    await t.pumpAndSettle();
    expect(find.text('المايكروفون مش متاح دلوقتي'), findsOneWidget);
    h.engine.failStart = false;
    await t.tap(find.text('حاول تاني'));
    await t.pump();
    expect(find.text('اضغط للإيقاف'), findsOneWidget);
  });

  testWidgets('denied mic explains and can open Settings', (t) async {
    final h = await Harness.create()..engine.permission = false;
    await t.pumpWidget(h.app());
    await t.tap(recordButton);
    await t.pumpAndSettle();
    expect(find.text('المايكروفون مقفول'), findsOneWidget);
    await t.tap(find.text('افتح الإعدادات'));
    await t.pumpAndSettle();
    expect(h.settingsOpened, 1);
  });


  Future<void> playRound(Harness h, WidgetTester t) async {
    await h.record(t, const Duration(seconds: 2));
    await h.record(t, const Duration(seconds: 2));
    await t.tap(find.text('جولة جديدة'));
    await t.pumpAndSettle();
  }

  testWidgets('free players see an interstitial every second round',
      (t) async {
    final h = await Harness.create();
    await t.pumpWidget(h.app());
    await playRound(h, t);
    expect(h.money.interstitials, 0);
    await playRound(h, t);
    expect(h.money.interstitials, 1);
    await playRound(h, t);
    expect(h.money.interstitials, 1);
    await playRound(h, t);
    expect(h.money.interstitials, 2);
  });

  test('round count survives an app restart', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final first = FakeMonetization(prefs);
    await first.roundFinished();
    expect(first.interstitials, 0);
    final afterRestart = FakeMonetization(prefs);
    await afterRestart.roundFinished();
    expect(afterRestart.interstitials, 1);
  });

  testWidgets('Pro players never see interstitials', (t) async {
    final h = await Harness.create(extra: {'pro': true});
    await t.pumpWidget(h.app());
    for (var i = 0; i < 3; i++) {
      await playRound(h, t);
    }
    expect(h.money.interstitials, 0);
  });

  testWidgets('riddle shares only the reversed take', (t) async {
    final h = await Harness.create();
    await t.pumpWidget(h.app());
    await h.record(t, const Duration(seconds: 2));
    await t.tap(find.text('ابعتها فزورة'));
    await t.pump();
    expect(h.sharer.files, ['take0.wav.rev']);
    expect(h.sharer.text, contains('فزورة'));
  });

  testWidgets('locked pack opens Pro; rewarded ad unlocks it for an hour',
      (t) async {
    final h = await Harness.create();
    await t.pumpWidget(h.app());
    await t.tap(find.byKey(const ValueKey('pack-button')));
    await t.pumpAndSettle();
    await t.tap(find.text('أمثال شعبية'));
    await t.pumpAndSettle();
    expect(find.text('بالعكس برو'), findsOneWidget);
    await t.tap(find.text('شوف إعلان وافتح الباقة دي ساعة'));
    await t.pumpAndSettle();
    expect(find.textContaining('أمثال شعبية'), findsWidgets);
    final shown = phrasesFor(arabic: true, pack: 'proverbs')
        .where((p) => find.text('«$p»').evaluate().isNotEmpty);
    expect(shown.length, 1);

    h.clock = h.clock.add(const Duration(hours: 1, minutes: 1));
    expect(h.money.unlockLeft('proverbs'), isNull);
  });

  testWidgets('buy button calls the store', (t) async {
    final h = await Harness.create();
    await t.pumpWidget(h.app());
    await t.tap(find.byKey(const ValueKey('pack-button')));
    await t.pumpAndSettle();
    await t.tap(find.text('اشترِ برو · EGP 149.99').last);
    await t.pumpAndSettle();
    await t.tap(find.text('اشترِ برو · EGP 149.99').last);
    await t.pumpAndSettle();
    expect(h.money.buys, 1);
  });

  testWidgets('granting Pro unlocks every pack', (t) async {
    final h = await Harness.create();
    await h.money.grantPro();
    for (final p in phrasePacks) {
      expect(h.money.isUnlocked(p), isTrue);
    }
    expect(h.prefs.getBool('pro'), isTrue);
  });
}
