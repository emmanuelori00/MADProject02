import 'dart:async';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'dart:ui';

import 'package:firebase_storage/firebase_storage.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';

import 'game_screen.dart';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';

import 'firebase_options.dart';
import 'stepquest_service.dart';
import 'validation.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const StepQuestApp());
}

class StepQuestApp extends StatefulWidget {
  const StepQuestApp({super.key});

  @override
  State<StepQuestApp> createState() => _StepQuestAppState();
}

class _StepQuestAppState extends State<StepQuestApp> {
  late Future<StepQuestService> startup = startFirebase();

  Future<StepQuestService> startFirebase() async {
    if (Firebase.apps.isEmpty) {
      await Firebase.initializeApp(
        options: DefaultFirebaseOptions.currentPlatform,
      );
      FirebaseFirestore.instance.settings = const Settings(
        persistenceEnabled: false,
      );
      if (const bool.fromEnvironment('USE_EMULATOR')) {
        await FirebaseAuth.instance.useAuthEmulator('10.0.2.2', 9099);
        FirebaseFirestore.instance.useFirestoreEmulator('10.0.2.2', 8080);
        await FirebaseStorage.instance.useStorageEmulator('10.0.2.2', 9199);
      }
    }
    if (!const bool.fromEnvironment('USE_EMULATOR')) {
      FlutterError.onError =
          FirebaseCrashlytics.instance.recordFlutterFatalError;
      PlatformDispatcher.instance.onError = (error, stack) {
        FirebaseCrashlytics.instance.recordError(error, stack, fatal: true);
        return true;
      };
    }
    return StepQuestService();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'StepQuest',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: const ColorScheme.light(
          primary: Colors.black,
          onPrimary: Colors.white,
          secondary: Colors.black,
          onSecondary: Colors.white,
          surface: Colors.white,
          onSurface: Colors.black,
          error: Colors.black,
          onError: Colors.white,
        ),
        scaffoldBackgroundColor: Colors.white,
        appBarTheme: const AppBarTheme(
          backgroundColor: Colors.white,
          foregroundColor: Colors.black,
        ),
      ),
      home: FutureBuilder<StepQuestService>(
        future: startup,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Scaffold(
              body: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text('Could not connect. Check your connection.'),
                    TextButton(
                      onPressed: () =>
                          setState(() => startup = startFirebase()),
                      child: const Text('Retry'),
                    ),
                  ],
                ),
              ),
            );
          }
          if (!snapshot.hasData) {
            return const Scaffold(
              body: Center(child: CircularProgressIndicator()),
            );
          }
          final service = snapshot.data!;
          return StreamBuilder<User?>(
            stream: service.authChanges,
            builder: (context, account) {
              if (account.connectionState == ConnectionState.waiting) {
                return const Scaffold(
                  body: Center(child: CircularProgressIndicator()),
                );
              }
              if (!account.hasData) return AccountScreen(service: service);
              return HomeScreen(
                key: ValueKey(account.data!.uid),
                service: service,
              );
            },
          );
        },
      ),
    );
  }
}

class AccountScreen extends StatefulWidget {
  const AccountScreen({super.key, required this.service});
  final StepQuestService service;

  @override
  State<AccountScreen> createState() => _AccountScreenState();
}

class _AccountScreenState extends State<AccountScreen> {
  final form = GlobalKey<FormState>();
  final email = TextEditingController();
  final password = TextEditingController();
  String mode = 'Sign in';
  String message = '';
  bool busy = false;

  @override
  void dispose() {
    email.dispose();
    password.dispose();
    super.dispose();
  }

  Future<void> submit({bool google = false}) async {
    if (!google && !form.currentState!.validate()) return;
    setState(() {
      busy = true;
      message = '';
    });
    try {
      if (google) {
        await widget.service.googleSignIn();
      } else if (mode == 'Register') {
        await widget.service.register(email.text, password.text);
      } else if (mode == 'Reset password') {
        await widget.service.resetPassword(email.text);
        if (mounted) {
          setState(
            () => message = 'If this email has an account, check its inbox for a reset link.',
          );
        }
      } else {
        await widget.service.signIn(email.text, password.text);
      }
    } catch (error) {
      if (mounted) setState(() => message = errorMessage(error));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  void changeMode(String next) {
    form.currentState!.reset();
    password.clear();
    setState(() {
      mode = next;
      message = '';
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('StepQuest')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text(mode),
          const SizedBox(height: 16),
          Form(
            key: form,
            child: Column(
              children: [
                TextFormField(
                  key: const Key('email'),
                  controller: email,
                  enabled: !busy,
                  decoration: const InputDecoration(labelText: 'Email'),
                  keyboardType: TextInputType.emailAddress,
                  autocorrect: false,
                  validator: validateEmail,
                ),
                if (mode != 'Reset password')
                  TextFormField(
                    key: const Key('password'),
                    controller: password,
                    enabled: !busy,
                    decoration: const InputDecoration(labelText: 'Password'),
                    obscureText: true,
                    validator: (value) => validatePassword(
                      value,
                      registering: mode == 'Register',
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          if (message.isNotEmpty) Text(message),
          ElevatedButton(
            key: const Key('submitAccount'),
            onPressed: busy ? null : submit,
            child: Text(busy ? 'Please wait...' : mode),
          ),
          if (mode == 'Sign in')
            OutlinedButton(
              onPressed: busy ? null : () => submit(google: true),
              child: const Text('Sign in with Google'),
            ),
          TextButton(
            onPressed: busy
                ? null
                : () => changeMode(mode == 'Sign in' ? 'Register' : 'Sign in'),
            child: Text(
              mode == 'Sign in' ? 'Create an account' : 'Back to sign in',
            ),
          ),
          if (mode == 'Sign in')
            TextButton(
              onPressed: busy ? null : () => changeMode('Reset password'),
              child: const Text('Forgot password?'),
            ),
        ],
      ),
    );
  }
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.service});
  final StepQuestService service;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  StreamSubscription<RemoteMessage>? foreground;
  StreamSubscription<RemoteMessage>? opened;
  @override
  void initState() {
    super.initState();
    if (!const bool.fromEnvironment('USE_EMULATOR')) {
      foreground = FirebaseMessaging.onMessage.listen(
        (message) => handleAlert(message, false),
      );
      opened = FirebaseMessaging.onMessageOpenedApp.listen(
        (message) => handleAlert(message, true),
      );
      FirebaseMessaging.instance.getInitialMessage().then((message) {
        if (message != null) handleAlert(message, true);
      });
    }
  }

  Future<void> handleAlert(RemoteMessage message, bool wasOpened) async {
    try {
      final uid = widget.service.auth.currentUser?.uid;
      if (uid == null || message.data['screen'] != 'guild') return;
      final character = await widget.service.db.doc('characters/$uid').get();
      if (character.data()?['guildId'] != message.data['guildId']) return;
      final prefs = await SharedPreferences.getInstance();
      final key = 'seen_$uid';
      final seen = prefs.getStringList(key) ?? [];
      final id = message.data['noticeId'] ?? message.messageId;
      if (id == null || seen.contains(id) || !mounted) return;
      seen.add(id);
      await prefs.setStringList(
        key,
        seen.length > 100 ? seen.sublist(seen.length - 100) : seen,
      );
      if (!mounted) return;
      void go() => Navigator.push(
        context,
        MaterialPageRoute<void>(
          builder: (_) =>
              GameScreen(service: widget.service, openGuildOnStart: true),
        ),
      );
      if (wasOpened) {
        go();
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('Your guild has an update.'),
            action: SnackBarAction(label: 'Open Guild', onPressed: go),
          ),
        );
      }
    } catch (_) {
      // The saved guild screen can still be opened when the connection returns.
    }
  }

  @override
  void dispose() {
    foreground?.cancel();
    opened?.cancel();
    super.dispose();
  }

  late Stream<DocumentSnapshot<Map<String, dynamic>>> characters = widget
      .service
      .characterChanges();

  void openSettings() => Navigator.push(
    context,
    MaterialPageRoute<void>(
      builder: (_) => SettingsScreen(service: widget.service),
    ),
  );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Home'),
        actions: [
          TextButton(onPressed: openSettings, child: const Text('Settings')),
        ],
      ),
      body: StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
        stream: characters,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('Could not load your character.'),
                  TextButton(
                    onPressed: () => setState(
                      () => characters = widget.service.characterChanges(),
                    ),
                    child: const Text('Retry'),
                  ),
                ],
              ),
            );
          }
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final character = snapshot.data!.data();
          return ListView(
            padding: const EdgeInsets.all(20),
            children: [
              if (character == null)
                const Text('Create your character to begin.')
              else ...[
                Text('Name: ${character['name']}'),
                Text('Avatar: ${character['avatar']}'),
                Text('Level: ${character['level']}'),
                Text('Experience: ${character['experience']}'),
                Text('Strength: ${character['strength']}'),
                Text(
                  'Inventory: ${(character['inventory'] as List).isEmpty ? 'Empty' : (character['inventory'] as List).join(', ')}',
                ),
              ],
              if (snapshot.data!.metadata.isFromCache)
                const Text(
                  'Showing the last loaded data. Waiting for the connection.',
                ),
              const SizedBox(height: 16),
              if (character != null)
                OutlinedButton(
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute<void>(
                      builder: (_) => GameScreen(service: widget.service),
                    ),
                  ),
                  child: const Text('Walk and play'),
                ),
              ElevatedButton(
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute<void>(
                    builder: (_) => CharacterScreen(
                      service: widget.service,
                      character: character,
                    ),
                  ),
                ),
                child: Text(
                  character == null ? 'Create character' : 'Edit character',
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class CharacterScreen extends StatefulWidget {
  const CharacterScreen({super.key, required this.service, this.character});
  final StepQuestService service;
  final Map<String, dynamic>? character;

  @override
  State<CharacterScreen> createState() => _CharacterScreenState();
}

class _CharacterScreenState extends State<CharacterScreen> {
  final form = GlobalKey<FormState>();
  late final name = TextEditingController(
    text: widget.character?['name'] as String? ?? '',
  );
  late String avatar = widget.character?['avatar'] as String? ?? 'Walker';
  bool busy = false;
  String message = '';

  @override
  void dispose() {
    name.dispose();
    super.dispose();
  }

  Future<void> save() async {
    if (!form.currentState!.validate()) return;
    setState(() {
      busy = true;
      message = '';
    });
    try {
      await widget.service.saveCharacter(name.text, avatar);
      if (mounted) Navigator.pop(context);
    } catch (error) {
      if (mounted) setState(() => message = errorMessage(error));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Character')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Form(
            key: form,
            child: Column(
              children: [
                TextFormField(
                  key: const Key('characterName'),
                  controller: name,
                  enabled: !busy,
                  decoration: const InputDecoration(labelText: 'Name'),
                  validator: validateCharacterName,
                ),
                DropdownButtonFormField<String>(
                  initialValue: avatar,
                  decoration: const InputDecoration(labelText: 'Avatar'),
                  items: characterStyles
                      .map(
                        (style) =>
                            DropdownMenuItem(value: style, child: Text(style)),
                      )
                      .toList(),
                  onChanged: busy
                      ? null
                      : (value) => setState(() => avatar = value!),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          if (message.isNotEmpty) Text(message),
          ElevatedButton(
            key: const Key('saveCharacter'),
            onPressed: busy ? null : save,
            child: Text(busy ? 'Saving...' : 'Save character'),
          ),
        ],
      ),
    );
  }
}

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key, required this.service});
  final StepQuestService service;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool busy = false;
  String message = '';

  Future<void> act({required bool signOut}) async {
    setState(() {
      busy = true;
      message = '';
    });
    try {
      if (signOut) {
        await widget.service.signOut();
        if (mounted) Navigator.popUntil(context, (route) => route.isFirst);
      } else {
        await widget.service.resetPassword(
          widget.service.auth.currentUser!.email!,
        );
        if (mounted) {
          setState(() => message = 'Check your email for a reset link.');
        }
      }
    } catch (error) {
      if (mounted) setState(() => message = errorMessage(error));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = widget.service.auth.currentUser;
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text('Email: ${user?.email ?? ''}'),
          if (message.isNotEmpty) Text(message),
          if (user?.providerData.any(
                (provider) => provider.providerId == 'password',
              ) ??
              false)
            TextButton(
              onPressed: busy ? null : () => act(signOut: false),
              child: const Text('Reset password'),
            ),
          ElevatedButton(
            onPressed: busy ? null : () => act(signOut: true),
            child: const Text('Sign out'),
          ),
        ],
      ),
    );
  }
}
