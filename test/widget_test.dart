import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:reverse_talk/main.dart';
import 'package:reverse_talk/screens/home_screen.dart';
import 'package:reverse_talk/screens/record_challenge_screen.dart';
import 'package:reverse_talk/screens/archive_projects_screen.dart';
import 'package:reverse_talk/screens/timer_blitz_screen.dart';
import 'package:reverse_talk/screens/party_challenge_screen.dart';
import 'package:reverse_talk/screens/voice_lab_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({
      'saved_challenges': jsonEncode([
        {
          'id': '101',
          'title': 'تحدي 14:30',
          'date': '30/10/2026',
          'originalPath': '/tmp/orig.wav',
          'reversedPath': '/tmp/rev.wav',
          'reconstructedPath': '/tmp/recon.wav',
          'score': 88,
          'aiText': '',
          'mode': 'classic',
        },
        {
          'id': '102',
          'title': 'سباق 15:10',
          'date': '30/10/2026',
          'originalPath': '/tmp/orig.wav',
          'reversedPath': '/tmp/rev.wav',
          'reconstructedPath': '/tmp/recon.wav',
          'score': 95,
          'aiText': 'شمس وقمر',
          'mode': 'timer',
        }
      ]),
      'user_xp': 120,
      'total_games': 5,
      'high_score': 92,
    });
  });

  testWidgets('HomeScreen renders single screen layout with 4 distinct game modes without stats', (WidgetTester tester) async {
    await tester.pumpWidget(const ReverseTalkApp());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('بالعكس'), findsOneWidget);
    expect(find.text('لعبة الكلام بالمقلوب'), findsOneWidget);
    expect(find.text('تحدي كلاسيكي'), findsOneWidget);
    expect(find.text('تحدي ضد الوقت'), findsOneWidget);
    expect(find.text('تحدي الشلّة'), findsOneWidget);
    expect(find.text('الطلاسم الفضائية'), findsOneWidget);
    expect(find.text('العب كلاسيكي'), findsOneWidget);
    expect(find.text('العب ضد الوقت'), findsOneWidget);
    expect(find.text('ابدأ دور الشلّة'), findsOneWidget);
    expect(find.text('جرّب المؤثرات'), findsOneWidget);
    expect(find.text('أعلى سكور'), findsNothing);
    expect(find.byType(HomeScreen), findsOneWidget);
  });

  testWidgets('Tapping العب كلاسيكي opens RecordChallengeScreen in classic mode', (WidgetTester tester) async {
    await tester.pumpWidget(const ReverseTalkApp());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    final classicBtn = find.text('العب كلاسيكي');
    expect(classicBtn, findsOneWidget);

    await tester.tap(classicBtn);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.byType(RecordChallengeScreen), findsOneWidget);
    expect(find.text('تسجيل الصوت الأول'), findsOneWidget);
    expect(find.textContaining('المود الكلاسيكي'), findsAtLeastNWidgets(1));
  });

  testWidgets('Tapping header history icon opens ArchiveProjectsScreen with split mode tabs', (WidgetTester tester) async {
    await tester.pumpWidget(const ReverseTalkApp());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    final archiveBtn = find.byIcon(Icons.history_rounded);
    expect(archiveBtn, findsOneWidget);

    await tester.tap(archiveBtn);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.byType(ArchiveProjectsScreen), findsOneWidget);
    expect(find.text('أرشيف الجولات'), findsOneWidget);
    expect(find.textContaining('الكل'), findsOneWidget);
    expect(find.textContaining('كلاسيكي'), findsWidgets);
    expect(find.text('تحدي 14:30'), findsOneWidget);
  });

  testWidgets('Tapping العب ضد الوقت opens TimerBlitzScreen with its unique countdown flow', (WidgetTester tester) async {
    await tester.pumpWidget(const ReverseTalkApp());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    final timerBtn = find.text('العب ضد الوقت');
    expect(timerBtn, findsOneWidget);

    await tester.tap(timerBtn);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.byType(TimerBlitzScreen), findsOneWidget);
    expect(find.text('تحدي ضد الوقت'), findsOneWidget);
    expect(find.text('مود السرعة والتكتكة'), findsOneWidget);
    expect(find.text('5 ثوانٍ'), findsOneWidget);
    expect(find.text('7 ثوانٍ'), findsWidgets);
    expect(find.text('10 ثوانٍ'), findsOneWidget);
  });

  testWidgets('Tapping ابدأ دور الشلّة opens PartyChallengeScreen with roster setup flow', (WidgetTester tester) async {
    await tester.pumpWidget(const ReverseTalkApp());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    final partyBtn = find.text('ابدأ دور الشلّة');
    expect(partyBtn, findsOneWidget);

    await tester.tap(partyBtn);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.byType(PartyChallengeScreen), findsOneWidget);
    expect(find.text('تحدي الشلّة والقعدة'), findsOneWidget);
    expect(find.text('مين هيلعب في القعدة؟'), findsOneWidget);
    expect(find.text('أحمد'), findsOneWidget);
    expect(find.text('سارة'), findsOneWidget);
    expect(find.text('كريم'), findsOneWidget);
    expect(find.text('تأكيد الشلّة وبدء دور الحكم'), findsOneWidget);
  });

  testWidgets('Tapping جرّب المؤثرات opens VoiceLabScreen with alien soundboard flow', (WidgetTester tester) async {
    await tester.pumpWidget(const ReverseTalkApp());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    final effectsBtn = find.text('جرّب المؤثرات');
    expect(effectsBtn, findsOneWidget);

    await tester.tap(effectsBtn);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.byType(VoiceLabScreen), findsOneWidget);
    expect(find.text('مختبر الطلاسم الفضائية'), findsOneWidget);
    expect(find.text('مختبر النبرات الفضائية'), findsOneWidget);
    expect(find.text('اضغط وسجّل عينة الصوت للمختبر'), findsOneWidget);
  });

  testWidgets('In Archive, tapping a timer project opens TimerBlitzScreen directly', (WidgetTester tester) async {
    await tester.pumpWidget(const ReverseTalkApp());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    // Open archive
    await tester.tap(find.byIcon(Icons.history_rounded));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.byType(ArchiveProjectsScreen), findsOneWidget);
    expect(find.text('سباق 15:10'), findsOneWidget);

    // Tap on the timer project card
    await tester.tap(find.text('سباق 15:10'));
    await tester.pumpAndSettle();

    // Should open TimerBlitzScreen with its result step!
    expect(find.byType(TimerBlitzScreen), findsOneWidget);
    expect(find.text('السكور الإجمالي الخاطف'), findsOneWidget);
    expect(find.text('95'), findsOneWidget);
  });
}
