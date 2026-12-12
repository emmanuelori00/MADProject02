class ChallengeCase {
  const ChallengeCase(
    this.name,
    this.steps,
    this.nextDaySteps, {
    this.level = 1,
    this.lastTwoFinished = false,
    this.maximum = 10000,
  });

  final String name;
  final List<int?> steps;
  final int nextDaySteps;
  final int level;
  final bool lastTwoFinished;
  final int maximum;
}

// Made-up daily totals used by both methods. They are not sensor evidence.
const challengeCases = [
  ChallengeCase('Low activity', [600, 800, 700, 900, 800, 600, 700], 800),
  ChallengeCase(
    'High activity',
    [6000, 7000, 6500, 7500, 7000, 8000, 7000],
    7200,
    level: 3,
    lastTwoFinished: true,
  ),
  ChallengeCase(
    'Rising activity',
    [1000, 1200, 1400, 1600, 1800, 2000, 2200],
    2400,
    level: 2,
    lastTwoFinished: true,
  ),
  ChallengeCase('Falling activity', [
    6000,
    5500,
    5000,
    4500,
    4000,
    3500,
    3000,
  ], 2800),
  ChallengeCase('Zero steps', [0, 0, 0, 0, 0, 0, 0], 0),
  ChallengeCase('Missing days', [
    1000,
    null,
    1200,
    null,
    1100,
    null,
    900,
  ], 1000),
  ChallengeCase('New account', [], 800),
  ChallengeCase(
    'Negative reading',
    [1000, 1100, -200, 900],
    1200,
    level: 3,
    lastTwoFinished: true,
  ),
  ChallengeCase(
    'Large spike',
    [1000, 1100, 900, 1000, 40000],
    1200,
    level: 3,
    lastTwoFinished: true,
  ),
  ChallengeCase('Low maximum', [3000, 3200, 2800], 1000, maximum: 800),
  ChallengeCase('Not enough usable days', [null, -1, 80000, 500], 900),
  ChallengeCase('Only the latest week', [
    40000,
    1000,
    1000,
    1000,
    1000,
    1000,
    1000,
    1000,
  ], 1000),
];
