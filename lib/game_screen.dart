import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/material.dart';

import 'game_service.dart';
import 'step_tracker.dart';
import 'stepquest_service.dart';
import 'challenge_screen.dart';

class GameScreen extends StatefulWidget {
  const GameScreen({
    super.key,
    required this.service,
    this.openGuildOnStart = false,
  });
  final StepQuestService service;
  final bool openGuildOnStart;
  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen> {
  late final game = GameService(widget.service);
  final tracker = StepTracker();
  final maximum = TextEditingController(text: '3000');
  final guildName = TextEditingController();
  final code = TextEditingController();
  final demoSteps = TextEditingController(text: '1000');
  late final characters = widget.service.characterChanges();
  late Stream<DocumentSnapshot<Map<String, dynamic>>> days = game.today();
  Timer? midnight;
  String currentDay = utcDay();
  String message = '';
  bool busy = false;
  double? progress;
  int photoVersion = 0;
  @override
  void initState() {
    super.initState();
    tracker.addListener(update);
    game.refreshConfig().then((_) => update()).catchError((Object e) {
      if (mounted) {
        setState(
          () => message =
              'Using the saved challenge setting. Config could not refresh.',
        );
      }
    });
    game.event('game_opened');
    if (widget.openGuildOnStart) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) openGuild();
      });
    }
    midnight = Timer.periodic(const Duration(seconds: 10), (_) {
      if (currentDay != utcDay() && mounted) {
        setState(() {
          currentDay = utcDay();
          days = game.today();
          message = 'A new UTC day started. Choose today’s quest.';
        });
      }
    });
  }

  void update() {
    if (mounted) setState(() {});
  }

  Future<void> run(Future<String> Function() task) async {
    if (busy) return;
    setState(() {
      busy = true;
      message = '';
    });
    try {
      final result = await task();
      if (mounted) setState(() => message = result);
    } catch (e) {
      if (mounted) {
        setState(
          () => message = e is StateError
              ? e.message.toString()
              : errorMessage(e),
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  void openGuild() => Navigator.push(
    context,
    MaterialPageRoute<void>(builder: (_) => GuildScreen(game: game)),
  );
  Widget button(String text, Future<String> Function() task) => OutlinedButton(
    onPressed: busy ? null : () => run(task),
    child: Text(text),
  );
  @override
  void dispose() {
    tracker.removeListener(update);
    tracker.dispose();
    maximum.dispose();
    guildName.dispose();
    code.dispose();
    demoSteps.dispose();
    midnight?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Walk and play')),
    bottomNavigationBar: message.isEmpty && !busy
        ? null
        : SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (busy) const LinearProgressIndicator(),
                  Text(message, key: const Key('gameMessage')),
                ],
              ),
            ),
          ),
    body: StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: characters,
      builder: (context, char) {
        if (char.hasError) {
          return const Center(
            child: Text(
              'Could not load your character. Check your connection.',
            ),
          );
        }
        if (!char.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final c = char.data!.data();
        if (c == null) {
          return const Center(child: Text('Create a character on Home first.'));
        }
        return ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Text(
              '${c['name']} · Level ${c['level']} · Strength ${c['strength']}',
            ),
            Text('Experience: ${c['experience']}'),
            Text('Items: ${(c['inventory'] as List).join(', ')}'),
            if (c['photoPath'] != null)
              FutureBuilder(
                future: game.photo(),
                key: ValueKey(photoVersion),
                builder: (context, s) {
                  if (s.hasError) return const Text('Picture unavailable.');
                  if (!s.hasData) return const Text('Loading picture...');
                  return Image.memory(s.data!, height: 100);
                },
              ),
            button('Choose character picture', () async {
              await game.uploadPhoto((v) {
                if (mounted) setState(() => progress = v);
              });
              photoVersion++;
              progress = null;
              return 'Picture selection finished.';
            }),
            if (progress != null) LinearProgressIndicator(value: progress),
            const SizedBox(height: 16),
            Text('Day: $currentDay (UTC)'),
            const Text(
              'Daily quests end at midnight UTC. No penalty for skipping. Steps are counted while this app is open; the first reading sets the baseline.',
            ),
            Text(tracker.message),
            Text(
              'Phone steps today: ${tracker.day == currentDay ? tracker.total : 0}',
            ),
            button('Allow activity and start counting', () async {
              await tracker.start();
              return tracker.message;
            }),
            button('Sync phone steps', () async {
              if (tracker.lastReading == null || tracker.day != currentDay) {
                throw StateError('Wait for a reading from today first.');
              }
              if (DateTime.now().difference(tracker.lastReading!).inMinutes >
                  5) {
                throw StateError(
                  'Reading is old. Walk with the app open and try again.',
                );
              }
              return game.action('steps', {
                'day': currentDay,
                'total': tracker.total,
              });
            }),
            if (usingEmulator) ...[
              const Text(
                'Local test mode: simulated readings. These are not real walking results.',
              ),
              TextField(
                controller: demoSteps,
                decoration: const InputDecoration(
                  labelText: 'Simulated daily total',
                ),
                keyboardType: TextInputType.number,
              ),
              button(
                'Sync simulated steps',
                () => game.action('steps', {
                  'day': currentDay,
                  'total': int.tryParse(demoSteps.text) ?? -1,
                }),
              ),
            ],
            StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
              stream: days,
              builder: (context, s) {
                if (s.hasError) {
                  return const Text('Could not load the daily total.');
                }
                final d = s.data?.data();
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Saved steps: ${d?['steps'] ?? 0} · Used in battles: ${d?['used'] ?? 0}',
                    ),
                    Text(
                      'Quest: ${d?['goal'] == null ? 'Not chosen' : '${d!['goal']} steps'}',
                    ),
                    if (d?['reason'] != null) Text(d!['reason'] as String),
                    Text(
                      'Quest claimed: ${d?['claimed'] == true ? 'Yes' : 'No'}',
                    ),
                  ],
                );
              },
            ),
            TextField(
              controller: maximum,
              decoration: const InputDecoration(
                labelText: 'Maximum quest goal (1–10000)',
              ),
              keyboardType: TextInputType.number,
            ),
            Text(
              'Adaptive challenge: ${game.adaptive ? 'On' : 'Off — fixed goal'}',
            ),
            button('Refresh challenge setting', () async {
              await game.refreshConfig();
              return 'Setting refreshed. A saved quest does not change.';
            }),
            button(
              'Choose today’s quest',
              () => game.action('quest', {
                'maximum': int.tryParse(maximum.text) ?? 0,
                'adaptive': game.adaptive,
              }),
            ),
            button('Claim daily quest', () => game.action('claimQuest')),
            button('Battle (500 saved steps)', () => game.action('battle')),
            const Text(
              'Enemy strength cycles 1, 2, 3. Strength at least equal to the enemy wins 30 XP; a loss gives 10 XP. Every 100 XP adds a level. Battles spend steps, but do not remove them from quest progress.',
            ),
            OutlinedButton(
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute<void>(
                  builder: (_) => ChallengeScreen(level: c['level'] as int),
                ),
              ),
              child: const Text('Compare challenge examples'),
            ),
            const SizedBox(height: 16),
            if (c['guildId'] == null) ...[
              TextField(
                controller: guildName,
                decoration: const InputDecoration(labelText: 'New guild name'),
              ),
              button(
                'Create guild',
                () => game.action('createGuild', {'name': guildName.text}),
              ),
              TextField(
                controller: code,
                decoration: const InputDecoration(labelText: 'Guild join code'),
              ),
              button(
                'Join guild',
                () => game.action('joinGuild', {'code': code.text.trim()}),
              ),
            ] else ...[
              SelectableText('Guild code: ${c['guildId']}'),
              OutlinedButton(
                onPressed: openGuild,
                child: const Text('Open Guild'),
              ),
              button('Claim guild reward', () => game.action('claimGuild')),
            ],
            button(
              'Enable guild alerts',
              () => game.enableAlerts(c['guildId'] as String?),
            ),
            if (busy) const LinearProgressIndicator(),
            if (!usingEmulator)
              TextButton(
                onPressed: () async {
                  final yes = await showDialog<bool>(
                    context: context,
                    builder: (context) => AlertDialog(
                      title: const Text('Test Crashlytics?'),
                      content: const Text(
                        'This closes StepQuest on purpose. Reopen the app to send the test report.',
                      ),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(context, false),
                          child: const Text('Cancel'),
                        ),
                        TextButton(
                          onPressed: () => Navigator.pop(context, true),
                          child: const Text('Crash test'),
                        ),
                      ],
                    ),
                  );
                  if (yes == true) FirebaseCrashlytics.instance.crash();
                },
                child: const Text('Crash report test'),
              ),
          ],
        );
      },
    ),
  );
}

class GuildScreen extends StatelessWidget {
  const GuildScreen({super.key, required this.game});
  final GameService game;
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Guild')),
    body: StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: game.account.characterChanges(),
      builder: (context, c) {
        final guild = c.data?.data()?['guildId'] as String?;
        if (guild == null) {
          return const Center(child: Text('Join a guild first.'));
        }
        return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: game.members(guild),
          builder: (context, s) {
            if (s.hasError) {
              return const Center(
                child: Text(
                  'Could not load the guild. Check your connection and membership.',
                ),
              );
            }
            if (!s.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            final members = s.data!.docs;
            final total = members.fold<int>(
              0,
              (n, m) => n + (m.data()['contribution'] as int),
            );
            return ListView(
              padding: const EdgeInsets.all(20),
              children: [
                SelectableText('Join code: $guild'),
                Text('Shared steps: $total / 10000'),
                const Text(
                  'New steps after joining count once. Equal scores share a rank. Names sort tied scores. At 10000 shared steps, each player who contributed at least 500 can claim 50 XP once.',
                ),
                for (var i = 0; i < members.length; i++)
                  ListTile(
                    title: Text(
                      '${1 + members.where((m) => (m.data()['contribution'] as int) > (members[i].data()['contribution'] as int)).length}. ${members[i].data()['name']}',
                    ),
                    subtitle: Text(
                      '${members[i].data()['role']} · ${members[i].data()['contribution']} steps · Reward ${members[i].data()['claimed'] ? 'claimed' : 'not claimed'}',
                    ),
                  ),
              ],
            );
          },
        );
      },
    ),
  );
}
