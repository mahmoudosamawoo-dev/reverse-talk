import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reverse_talk/screens/challenge_flow_screen.dart';
import 'package:reverse_talk/widgets/retro_cassette_deck.dart';
import 'package:reverse_talk/widgets/bouncy_3d_button.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('RetroCassetteDeck renders and animates properly', (WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: RetroCassetteDeck(
            mode: CassetteMode.recording,
            isReverse: false,
            label: 'SIDE A • تسجيلك الأصلي',
          ),
        ),
      ),
    );

    expect(find.text('SIDE A • تسجيلك الأصلي'), findsOneWidget);
    expect(find.byType(RetroCassetteDeck), findsOneWidget);

    // Pump a few frames for animation
    await tester.pump(const Duration(milliseconds: 300));
  });

  testWidgets('Bouncy3DButton handles taps and displays content', (WidgetTester tester) async {
    bool tapped = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Bouncy3DButton(
            onPressed: () => tapped = true,
            child: const Text('اضغط هنا'),
          ),
        ),
      ),
    );

    expect(find.text('اضغط هنا'), findsOneWidget);
    await tester.tap(find.text('اضغط هنا'));
    await tester.pumpAndSettle();
    expect(tapped, isTrue);
  });

  testWidgets('ChallengeFlowScreen renders initial step cleanly', (WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: ChallengeFlowScreen(),
      ),
    );

    expect(find.text('بالعكس 🔄'), findsOneWidget);
    expect(find.text('سجّل جملتك العادية 🎙️'), findsOneWidget);
    expect(find.byType(RetroCassetteDeck), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 200));
  });
}
