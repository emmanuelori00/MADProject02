import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:stepquest/challenge_screen.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Challenge preview works on Android with test data', (
    tester,
  ) async {
    // This checks the preview screen, not Firebase or a real step sensor.
    await tester.pumpWidget(const MaterialApp(home: ChallengeScreen(level: 1)));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('challengeSteps')),
      '1000, 1100, 900, 40000',
    );
    await tester.enterText(find.byKey(const Key('challengeMaximum')), '800');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Compare goals'));
    await tester.tap(find.text('Compare goals'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Suggested goal: 800 steps'));
    expect(find.text('Suggested goal: 800 steps'), findsOneWidget);
    expect(find.text('Days ignored: 1'), findsOneWidget);
    expect(find.text('Fixed goal: 800 steps'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
