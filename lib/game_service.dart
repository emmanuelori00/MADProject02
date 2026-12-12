import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:firebase_remote_config/firebase_remote_config.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'stepquest_service.dart';
import 'step_tracker.dart';

const usingEmulator = bool.fromEnvironment('USE_EMULATOR');

class GameService {
  GameService(this.account);
  final StepQuestService account;
  String get uid => account.auth.currentUser!.uid;
  FirebaseFirestore get db => account.db;
  bool adaptive = true;

  Stream<DocumentSnapshot<Map<String, dynamic>>> today() =>
      db.doc('users/$uid/days/${utcDay()}').snapshots();
  Stream<QuerySnapshot<Map<String, dynamic>>> members(String guild) => db
      .collection('guilds/$guild/members')
      .orderBy('contribution', descending: true)
      .orderBy('name')
      .snapshots();

  Future<void> event(String name) async {
    if (!usingEmulator) {
      try {
        await FirebaseAnalytics.instance.logEvent(name: name);
      } catch (_) {
        /* Gameplay does not depend on analytics. */
      }
    }
  }

  Future<void> refreshConfig() async {
    if (usingEmulator) return;
    final config = FirebaseRemoteConfig.instance;
    await config.setDefaults({'adaptive_challenges': true});
    await config.setConfigSettings(
      RemoteConfigSettings(
        fetchTimeout: const Duration(seconds: 10),
        minimumFetchInterval: Duration.zero,
      ),
    );
    await config.fetchAndActivate();
    adaptive = config.getBool('adaptive_challenges');
  }

  Future<String> action(
    String type, [
    Map<String, dynamic> payload = const {},
  ]) async {
    try {
      return await sendAction(
        type,
        payload,
      ).timeout(const Duration(seconds: 30));
    } on TimeoutException {
      throw StateError(
        'No confirmation yet. Reconnect and tap again to check the same request.',
      );
    } on FirebaseException catch (error) {
      if ([
        'permission-denied',
        'invalid-argument',
        'unauthenticated',
      ].contains(error.code)) {
        final prefs = await SharedPreferences.getInstance();
        await prefs.remove('pending_$uid');
      }
      rethrow;
    }
  }

  Future<String> sendAction(String type, Map<String, dynamic> payload) async {
    final prefs = await SharedPreferences.getInstance();
    final key = 'pending_$uid';
    final old = prefs.getString(key);
    DocumentReference<Map<String, dynamic>> ref;
    if (old != null) {
      final saved = jsonDecode(old) as Map<String, dynamic>;
      ref = db.doc('users/$uid/actions/${saved['id']}');
      final snap = await ref.get(const GetOptions(source: Source.server));
      if (snap.exists && snap.data()!['status'] != 'pending') {
        await prefs.remove(key);
        // Display the old result; do not silently perform a second action.
        return 'Previous request: ${snap.data()!['result']}';
      }
      if (!snap.exists) {
        await ref.set({
          'type': saved['type'],
          'payload': saved['payload'],
          'status': 'pending',
          'createdAt': FieldValue.serverTimestamp(),
        });
      }
    } else {
      ref = db.collection('users/$uid/actions').doc();
      await prefs.setString(
        key,
        jsonEncode({'id': ref.id, 'type': type, 'payload': payload}),
      );
      await ref.set({
        'type': type,
        'payload': payload,
        'status': 'pending',
        'createdAt': FieldValue.serverTimestamp(),
      });
    }
    try {
      final result = await ref
          .snapshots()
          .firstWhere((s) => s.exists && s.data()!['status'] != 'pending')
          .timeout(const Duration(seconds: 25));
      await prefs.remove(key);
      if (result.data()!['status'] == 'error') {
        throw StateError(result.data()!['result'] as String);
      }
      await event('action_$type');
      return result.data()!['result'] as String;
    } on TimeoutException {
      throw StateError(
        'Still waiting for the server. Tap again to check the same request.',
      );
    }
  }

  Future<void> uploadPhoto(void Function(double) progress) async {
    final photo = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      maxWidth: 600,
      maxHeight: 600,
      imageQuality: 75,
    );
    if (photo == null) return;
    final bytes = await photo.readAsBytes();
    if (bytes.length >= 2 * 1024 * 1024) {
      throw StateError('Choose a picture smaller than 2 MB.');
    }
    final png = bytes.length > 4 && bytes[0] == 137 && bytes[1] == 80;
    final jpeg = bytes.length > 2 && bytes[0] == 255 && bytes[1] == 216;
    if (!png && !jpeg) throw StateError('Choose a JPG or PNG picture.');
    final path = 'avatars/$uid/profile.jpg';
    final upload = FirebaseStorage.instance
        .ref(path)
        .putData(
          bytes,
          SettableMetadata(contentType: png ? 'image/png' : 'image/jpeg'),
        );
    final subscription = upload.snapshotEvents.listen(
      (s) =>
          progress(s.totalBytes == 0 ? 0 : s.bytesTransferred / s.totalBytes),
    );
    try {
      await upload;
      await db.doc('characters/$uid').update({
        'photoPath': path,
        'updatedAt': FieldValue.serverTimestamp(),
      });
      await event('photo_uploaded');
    } finally {
      await subscription.cancel();
    }
  }

  Future<Uint8List?> photo() => FirebaseStorage.instance
      .ref('avatars/$uid/profile.jpg')
      .getData(2 * 1024 * 1024);

  Future<String> enableAlerts(String? guild) async {
    if (usingEmulator) {
      return 'Push delivery needs a cloud build. Emulator alerts are not delivered.';
    }
    final permission = await FirebaseMessaging.instance.requestPermission();
    if (permission.authorizationStatus == AuthorizationStatus.denied) {
      return 'Notifications were denied.';
    }
    if (guild != null) {
      await FirebaseMessaging.instance.subscribeToTopic('guild_$guild');
    }
    return guild == null
        ? 'Notifications allowed. Join a guild to get its updates.'
        : 'Guild notifications enabled.';
  }
}
