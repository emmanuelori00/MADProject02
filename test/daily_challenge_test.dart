import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:stepquest/challenge_cases.dart';
import 'package:stepquest/daily_challenge.dart';

DailyChallenge choose(
  List<int?> steps, {
  int level = 1,
  bool finished = false,
  int cap = 10000,
}) {
  return chooseDailyChallenge(
    recentSteps: steps,
    level: level,
    recentQuestResults: [finished, finished],
    maximumGoal: cap,
  );
}

void main() {
  test('Uses the recent average without changing the input', () {
    final steps = [1000, 2000, 3000];
    expect(choose(steps).goal, 2000);
    expect(steps, [1000, 2000, 3000]);
  });

  test('Increase needs level 2 and the last two finished quests', () {
    expect(choose([1000, 1000, 1000], level: 2, finished: true).goal, 1100);
    expect(choose([1000, 1000, 1000], finished: true).goal, 1000);
    expect(choose([1000, 1000, 1000], level: 2).goal, 1000);
    expect(
      chooseDailyChallenge(
        recentSteps: [1000, 1000, 1000],
        level: 2,
        recentQuestResults: [true, true, false],
        maximumGoal: 10000,
      ).goal,
      1000,
    );
  });

  test('Backup needs fewer than three usable days and respects the cap', () {
    expect(choose([]).usedBackup, isTrue);
    expect(choose([500, 600]).goal, 1000);
    expect(choose([500, 600, 700]).usedBackup, isFalse);
    expect(choose([], cap: 200).goal, 200);
  });

  test('Bad readings and spikes cannot raise the goal', () {
    final result = choose(
      [1000, 1100, 900, 1000, 40000, -1, null],
      level: 3,
      finished: true,
    );
    expect(result.goal, 1000);
    expect(result.ignoredDays, 3);
    expect(result.usedBackup, isFalse);
    expect(choose([null, -1, 80000, 500]).usedBackup, isTrue);
  });

  test('Only the latest seven days count, including missing days', () {
    expect(
      choose([40000, 1000, 1000, 1000, 1000, 1000, 1000, 1000]).goal,
      1000,
    );
    expect(
      choose([1000, 1000, 1000, null, null, null, null, null, null, null])
          .usedBackup,
      isTrue,
    );
  });

  test(
    'Zero history offers rest, and every goal respects the selected maximum',
    () {
      expect(choose([0, 0, 0]).goal, 0);
      for (final cap in [1, 100, 800, 3000, 50000]) {
        final goal = choose(
          [3000, 3000, 3000],
          level: 3,
          finished: true,
          cap: cap,
        ).goal;
        expect(goal, inInclusiveRange(0, cap));
        expect(fixedDailyGoal(cap), min(3000, cap));
      }
    },
  );

  test('Invalid player settings are rejected', () {
    for (final cap in [-1, 0, 50001]) {
      expect(() => choose([], cap: cap), throwsArgumentError);
      expect(() => fixedDailyGoal(cap), throwsArgumentError);
    }
    expect(() => choose([], level: 0), throwsArgumentError);
  });

  test('Fixed scenarios compare completion and game limits', () {
    var completed = 0;
    var fixedCompleted = 0;
    var restDays = 0;
    var violations = 0;
    var backups = 0;
    for (final example in challengeCases) {
      final result = choose(
        example.steps,
        level: example.level,
        finished: example.lastTwoFinished,
        cap: example.maximum,
      );
      final baseline = fixedDailyGoal(example.maximum);
      if (result.goal == 0) {
        restDays++;
      } else if (example.nextDaySteps >= result.goal) {
        completed++;
      }
      if (example.nextDaySteps >= baseline) fixedCompleted++;
      if (result.goal < 0 || result.goal > example.maximum) violations++;
      if (result.usedBackup) backups++;
      // ignore: avoid_print
      print(
        '${example.name}: suggested=${result.goal}, fixed=$baseline, next=${example.nextDaySteps}, backup=${result.usedBackup}',
      );
    }
    expect(violations, 0);
    expect(restDays, 1);
    expect(backups, 2);
    // Both rates use all scenarios; rest days are not successful quests.
    // ignore: avoid_print
    print(
      'Scenarios=${challengeCases.length}; completed=$completed; fixedCompleted=$fixedCompleted; restDays=$restDays; limitViolations=$violations; backups=$backups',
    );
  });
}
