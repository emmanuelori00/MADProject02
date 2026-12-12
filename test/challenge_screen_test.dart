import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stepquest/challenge_screen.dart';

void main() {
  testWidgets('Preview explains backup and compares a changed goal', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: ChallengeScreen(level: 1)));
    expect(find.textContaining('Test inputs only'), findsOneWidget);
    await tester.tap(find.text('Compare goals'));
    await tester.pump();
    expect(find.text('Suggested goal: 1000 steps'), findsOneWidget);
    expect(find.text('Backup used: Yes'), findsOneWidget);
    await tester.enterText(
      find.byKey(const Key('challengeSteps')),
      '1000, 2000, 3000',
    );
    await tester.enterText(find.byKey(const Key('challengeMaximum')), '1500');
    await tester.ensureVisible(find.text('Compare goals'));
    await tester.tap(find.text('Compare goals'));
    await tester.pump();
    expect(find.text('Suggested goal: 1500 steps'), findsOneWidget);
    expect(find.text('Fixed goal: 1500 steps'), findsOneWidget);
    expect(find.text('Backup used: No'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Bad text and maximum show errors instead of a goal', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: ChallengeScreen(level: 1)));
    await tester.enterText(find.byKey(const Key('challengeSteps')), 'hello');
    await tester.tap(find.text('Compare goals'));
    await tester.pump();
    expect(
      find.text('Use whole numbers or ? for missing days.'),
      findsOneWidget,
    );
    await tester.enterText(
      find.byKey(const Key('challengeSteps')),
      '1000, ?, 1200',
    );
    await tester.enterText(find.byKey(const Key('challengeMaximum')), '0');
    await tester.tap(find.text('Compare goals'));
    await tester.pump();
    expect(
      find.text('Choose a maximum from 1 to 50000 steps.'),
      findsOneWidget,
    );
    expect(find.textContaining('Suggested goal:'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
