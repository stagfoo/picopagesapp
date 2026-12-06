import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:picopages/screens/onboarding_screen.dart';

void main() {
  testWidgets('shows the four promises and finishes without a pack', (tester) async {
    bool? result;
    await tester.pumpWidget(MaterialApp(
      home: OnboardingScreen(starterPackAvailable: false, onDone: (v) => result = v),
    ));
    for (final word in ['Offline', 'Private', 'Your files', 'No account']) {
      expect(find.text(word), findsOneWidget);
    }
    expect(find.text('Start with a few pages'), findsNothing);
    await tester.tap(find.text('Get started'));
    expect(result, isFalse);
  });

  testWidgets('offers the starter pack when one ships', (tester) async {
    bool? result;
    await tester.pumpWidget(MaterialApp(
      home: OnboardingScreen(starterPackAvailable: true, onDone: (v) => result = v),
    ));
    await tester.tap(find.text('Start with a few pages'));
    expect(result, isTrue);
  });
}
