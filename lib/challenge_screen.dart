import 'package:flutter/material.dart';

import 'challenge_cases.dart';
import 'daily_challenge.dart';

class ChallengeScreen extends StatefulWidget {
  const ChallengeScreen({super.key, required this.level});
  final int level;

  @override
  State<ChallengeScreen> createState() => _ChallengeScreenState();
}

class _ChallengeScreenState extends State<ChallengeScreen> {
  final steps = TextEditingController();
  final maximum = TextEditingController(text: '3000');
  late final level = TextEditingController(text: widget.level.toString());
  bool lastTwoFinished = false;
  DailyChallenge? result;
  int? fixedGoal;
  String error = '';

  @override
  void dispose() {
    steps.dispose();
    maximum.dispose();
    level.dispose();
    super.dispose();
  }

  void calculate() {
    try {
      final history = <int?>[];
      if (steps.text.trim().isNotEmpty) {
        for (final part in steps.text.split(',')) {
          if (part.trim().isEmpty || part.trim() == '?') {
            history.add(null);
          } else {
            final value = int.tryParse(part.trim());
            if (value == null) {
              throw const FormatException(
                'Use whole numbers or ? for missing days.',
              );
            }
            history.add(value);
          }
        }
      }
      final cap = int.tryParse(maximum.text.trim());
      final playerLevel = int.tryParse(level.text.trim());
      if (cap == null || cap < 1 || cap > largestDailyReading) {
        throw const FormatException('Choose a maximum from 1 to 50000 steps.');
      }
      if (playerLevel == null || playerLevel < 1) {
        throw const FormatException('Level must be at least 1.');
      }
      final challenge = chooseDailyChallenge(
        recentSteps: history,
        level: playerLevel,
        recentQuestResults: [lastTwoFinished, lastTwoFinished],
        maximumGoal: cap,
      );
      setState(() {
        result = challenge;
        fixedGoal = fixedDailyGoal(cap);
        error = '';
      });
    } on FormatException catch (problem) {
      setState(() {
        error = problem.message;
        result = null;
        fixedGoal = null;
      });
    }
  }

  void loadCase(ChallengeCase example) {
    steps.text = example.steps
        .map((value) => value?.toString() ?? '?')
        .join(', ');
    maximum.text = example.maximum.toString();
    level.text = example.level.toString();
    lastTwoFinished = example.lastTwoFinished;
    calculate();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Daily challenge preview')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          const Text(
            'Test inputs only. These numbers are not phone step readings and do not give rewards.',
          ),
          const SizedBox(height: 16),
          DropdownButtonFormField<ChallengeCase>(
            decoration: const InputDecoration(
              labelText: 'Try a made-up example',
            ),
            items: challengeCases
                .map(
                  (item) =>
                      DropdownMenuItem(value: item, child: Text(item.name)),
                )
                .toList(),
            onChanged: (item) {
              if (item != null) loadCase(item);
            },
          ),
          TextField(
            key: const Key('challengeSteps'),
            controller: steps,
            decoration: const InputDecoration(
              labelText: 'Daily steps, oldest to newest',
            ),
          ),
          const Text(
            'Separate days with commas. Use ? for a missing day. Only the latest 7 days count.',
          ),
          TextField(
            key: const Key('challengeMaximum'),
            controller: maximum,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: 'Maximum goal'),
          ),
          TextField(
            controller: level,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: 'Test level'),
          ),
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Finished the last 2 quests'),
            value: lastTwoFinished,
            onChanged: (value) =>
                setState(() => lastTwoFinished = value ?? false),
          ),
          ElevatedButton(
            onPressed: calculate,
            child: const Text('Compare goals'),
          ),
          if (error.isNotEmpty) Text(error),
          if (result != null) ...[
            const SizedBox(height: 16),
            Text('Suggested goal: ${result!.goal} steps'),
            Text(result!.reason),
            Text('Backup used: ${result!.usedBackup ? 'Yes' : 'No'}'),
            Text('Days ignored: ${result!.ignoredDays}'),
            Text('Fixed goal: $fixedGoal steps'),
          ],
          const SizedBox(height: 16),
          const Text(
            'You can skip a challenge. These are game goals, not medical advice. Inputs stay on this screen and are not uploaded.',
          ),
        ],
      ),
    );
  }
}
