import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:stepquest/main.dart' as app;

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Register, create, edit, sign out, sign in, and reset password', (
    tester,
  ) async {
    expect(
      const bool.fromEnvironment('USE_EMULATOR'),
      isTrue,
      reason: 'Run this test with Firebase emulators only.',
    );
    app.main();
    Future<void> waitFor(Finder finder) async {
      for (var i = 0; i < 80; i++) {
        await tester.pump(const Duration(milliseconds: 250));
        if (finder.evaluate().isNotEmpty) return;
      }
      fail('Did not find $finder');
    }

    Future<void> tap(String text) async {
      final finder = find.text(text);
      await waitFor(finder);
      await tester.ensureVisible(finder);
      await tester.tap(finder);
      await tester.pumpAndSettle();
    }

    while (Firebase.apps.isEmpty) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    await FirebaseAuth.instance.signOut();
    await waitFor(find.byKey(const Key('email')));
    await tap('Create an account');
    await tester.tap(find.byKey(const Key('submitAccount')));
    await tester.pumpAndSettle();
    expect(find.text('Enter a valid email.'), findsOneWidget);
    final email = 'week1-${DateTime.now().millisecondsSinceEpoch}@example.test';
    await tester.enterText(find.byKey(const Key('email')), email);
    await tester.enterText(find.byKey(const Key('password')), 'Week1Test123!');
    await tester.tap(find.byKey(const Key('submitAccount')));
    await waitFor(find.text('Create character'));
    final uid = FirebaseAuth.instance.currentUser!.uid;
    await tap('Create character');
    await tester.tap(find.byKey(const Key('saveCharacter')));
    await tester.pumpAndSettle();
    expect(find.text('Enter a character name.'), findsOneWidget);
    await tester.enterText(
      find.byKey(const Key('characterName')),
      'Test Walker',
    );
    await tester.tap(find.byKey(const Key('saveCharacter')));
    await waitFor(find.text('Name: Test Walker'));
    expect(find.text('Level: 1'), findsOneWidget);
    await tap('Edit character');
    await tester.enterText(
      find.byKey(const Key('characterName')),
      'Test Runner',
    );
    await tester.tap(find.byType(DropdownButtonFormField<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Runner').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('saveCharacter')));
    await waitFor(find.text('Name: Test Runner'));
    expect(find.text('Avatar: Runner'), findsOneWidget);
    await tap('Settings');
    await tap('Sign out');
    await waitFor(find.byKey(const Key('email')));
    await tester.enterText(find.byKey(const Key('email')), email);
    await tester.enterText(find.byKey(const Key('password')), 'Week1Test123!');
    await tester.tap(find.byKey(const Key('submitAccount')));
    await waitFor(find.text('Name: Test Runner'));
    expect(FirebaseAuth.instance.currentUser!.uid, uid);
    expect(find.text('Avatar: Runner'), findsOneWidget);
    await tap('Settings');
    await tap('Reset password');
    await waitFor(find.text('Check your email for a reset link.'));
    expect(tester.takeException(), isNull);
    await tap('Sign out');
  });
}
