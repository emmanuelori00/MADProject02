import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:stepquest/main.dart' as app;
import 'package:stepquest/game_service.dart';
import 'package:stepquest/stepquest_service.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('Walk, quest, battle, guild and reloaded state', (tester) async {
    expect(usingEmulator, isTrue);
    app.main();
    Future<void> waitFor(Finder finder) async {
      for (var i = 0; i < 150; i++) {
        await tester.pump(const Duration(milliseconds: 250));
        if (finder.evaluate().isNotEmpty) return;
      }
      fail('Did not find $finder');
    }

    Future<void> tap(String text) async {
      final f = find.text(text);
      if (f.evaluate().isEmpty) {
        await tester.scrollUntilVisible(f, 350, maxScrolls: 30);
      }
      await tester.ensureVisible(f);
      await tester.tap(f);
      await tester.pump(const Duration(milliseconds: 300));
    }

    while (Firebase.apps.isEmpty) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    await FirebaseAuth.instance.signOut();
    await waitFor(find.byKey(const Key('email')));
    await tap('Create an account');
    await tester.enterText(
      find.byKey(const Key('email')),
      'game-${DateTime.now().millisecondsSinceEpoch}@example.test',
    );
    await tester.enterText(find.byKey(const Key('password')), 'LocalDemo123!');
    await tester.tap(find.byKey(const Key('submitAccount')));
    await waitFor(find.text('Create character'));
    await tap('Create character');
    await tester.enterText(
      find.byKey(const Key('characterName')),
      'Demo Walker',
    );
    await tester.tap(find.byKey(const Key('saveCharacter')));
    await waitFor(find.text('Name: Demo Walker'));
    await tap('Walk and play');
    await waitFor(find.text('Walk and play'));
    await tap('Sync simulated steps');
    await waitFor(find.textContaining('1000 steps saved'));
    await tap('Choose today’s quest');
    await waitFor(find.textContaining('Today’s goal: 1000'));
    await tap('Claim daily quest');
    await waitFor(find.text('Quest claimed: 50 experience.'));
    await tap('Claim daily quest');
    await waitFor(find.text('Today’s quest was already claimed.'));
    await tap('Battle (500 saved steps)');
    await waitFor(find.textContaining('Won: 30 experience'));
    await tap('Battle (500 saved steps)');
    await waitFor(find.textContaining('Lost: 10 experience'));
    await tap('Battle (500 saved steps)');
    await waitFor(find.text('Walk 500 more steps for this encounter.'));
    final guildField = find.widgetWithText(TextField, 'New guild name');
    if (guildField.evaluate().isEmpty) {
      await tester.scrollUntilVisible(guildField, 350);
    }
    await tester.enterText(guildField, 'Walking Club');
    await tap('Create guild');
    await waitFor(find.textContaining('Guild created. Join code:'));
    await tap('Open Guild');
    await waitFor(find.text('Shared steps: 0 / 10000'));
    expect(find.textContaining('Demo Walker'), findsWidgets);
    await tester.pageBack();
    await tester.pump(const Duration(milliseconds: 300));
    // Restore the service after navigation and confirm authoritative saved state.
    final service = StepQuestService();
    final saved = await FirebaseFirestore.instance
        .doc('characters/${service.auth.currentUser!.uid}')
        .get();
    expect(saved.data()!['experience'], 90);
    expect(saved.data()!['inventory'], contains('Quest badge'));
    final game = GameService(service);
    final db = FirebaseFirestore.instance;
    await db.disableNetwork();
    try {
      await game.action('battle');
      fail('Offline action must not be confirmed.');
    } catch (e) {
      expect(e.toString(), contains('confirmation'));
    }
    await db.enableNetwork();
    // Repeating checks the same pending request instead of awarding twice.
    try {
      final check = await game.action('battle');
      expect(check, contains('Walk 500 more steps'));
    } on StateError catch (e) {
      expect(e.message, contains('Walk 500 more steps'));
    }
    expect(
      (await db.doc('characters/${service.auth.currentUser!.uid}').get())
          .data()!['experience'],
      90,
    );
    expect(tester.takeException(), isNull);
  });
}
