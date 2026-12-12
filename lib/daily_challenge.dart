import 'dart:math';

class DailyChallenge {
  const DailyChallenge({
    required this.goal,
    required this.reason,
    required this.usedBackup,
    required this.ignoredDays,
  });

  final int goal;
  final String reason;
  final bool usedBackup;
  final int ignoredDays;
}

// These are game limits, not health recommendations.
const largestDailyReading = 50000;

DailyChallenge chooseDailyChallenge({
  required List<int?> recentSteps,
  required int level,
  required List<bool> recentQuestResults,
  required int maximumGoal,
}) {
  if (maximumGoal < 1 || maximumGoal > largestDailyReading) {
    throw ArgumentError('Choose a maximum from 1 to 50000 steps.');
  }
  if (level < 1) throw ArgumentError('Level must be at least 1.');

  // Input order is oldest to newest. Missing days keep their place.
  final recent = recentSteps.skip(max(0, recentSteps.length - 7)).toList();
  var valid = recent
      .whereType<int>()
      .where((steps) => steps >= 0 && steps <= largestDailyReading)
      .toList();
  var ignored = recent.length - valid.length;

  // One unusually high day should not increase tomorrow's goal.
  if (valid.length >= 3) {
    final sorted = [...valid]..sort();
    final middle = sorted.length ~/ 2;
    final median = sorted.length.isOdd
        ? sorted[middle].toDouble()
        : (sorted[middle - 1] + sorted[middle]) / 2;
    final limit = max(1000, median * 3);
    final filtered = valid.where((steps) => steps <= limit).toList();
    ignored += valid.length - filtered.length;
    valid = filtered;
  }

  if (valid.length < 3) {
    return DailyChallenge(
      goal: min(1000, maximumGoal),
      reason: 'Fewer than 3 usable days. Using the backup goal.',
      usedBackup: true,
      ignoredDays: ignored,
    );
  }

  final average = valid.reduce((a, b) => a + b) / valid.length;
  final lastTwoFinished =
      recentQuestResults.length >= 2 &&
      recentQuestResults[recentQuestResults.length - 1] &&
      recentQuestResults[recentQuestResults.length - 2];
  final increase = level >= 2 && lastTwoFinished && ignored == 0;
  final suggested = (average * (increase ? 1.1 : 1)).floor();
  final goal = min(suggested, maximumGoal);
  var reason = increase
      ? 'Level 2 or higher and the last 2 quests finished: average plus 10%.'
      : 'Using the recent average without an increase.';
  if (ignored > 0) reason += ' Missing or unusual days did not raise the goal.';
  if (suggested > maximumGoal) reason += ' Limited to your maximum.';
  if (goal == 0) reason = 'Recent steps are zero. Take a rest day or skip.';

  return DailyChallenge(
    goal: goal,
    reason: reason,
    usedBackup: false,
    ignoredDays: ignored,
  );
}

int fixedDailyGoal(int maximumGoal) {
  if (maximumGoal < 1 || maximumGoal > largestDailyReading) {
    throw ArgumentError('Choose a maximum from 1 to 50000 steps.');
  }
  return min(3000, maximumGoal);
}
