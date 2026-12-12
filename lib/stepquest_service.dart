import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';

import 'validation.dart';

class StepQuestService {
  final auth = FirebaseAuth.instance;
  final db = FirebaseFirestore.instance;
  late final authChanges = auth.authStateChanges();
  Future<void>? googleReady;

  Future<void> register(String email, String password) async {
    await auth.createUserWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
  }

  Future<void> signIn(String email, String password) async {
    await auth.signInWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
  }

  Future<void> resetPassword(String email) =>
      auth.sendPasswordResetEmail(email: email.trim());

  Future<void> googleSignIn() async {
    googleReady ??= GoogleSignIn.instance.initialize();
    await googleReady;
    final account = await GoogleSignIn.instance.authenticate();
    final credential = GoogleAuthProvider.credential(
      idToken: account.authentication.idToken,
    );
    await auth.signInWithCredential(credential);
  }

  Future<void> signOut() async {
    await auth.signOut();
    if (googleReady != null) {
      try {
        await GoogleSignIn.instance.signOut();
      } catch (_) {
        // The Firebase session is already signed out.
      }
    }
  }

  Stream<DocumentSnapshot<Map<String, dynamic>>> characterChanges() => db
      .collection('characters')
      .doc(auth.currentUser!.uid)
      .snapshots(includeMetadataChanges: true);

  Future<void> saveCharacter(String name, String avatar) async {
    if (validateCharacterName(name) != null ||
        !characterStyles.contains(avatar)) {
      throw ArgumentError('Invalid character.');
    }
    final uid = auth.currentUser!.uid;
    final character = db.collection('characters').doc(uid);
    final user = db.collection('users').doc(uid);
    await db
        .runTransaction((transaction) async {
          final savedCharacter = await transaction.get(character);
          final savedUser = await transaction.get(user);
          if (!savedUser.exists) {
            transaction.set(user, {
              'role': 'player',
              'createdAt': FieldValue.serverTimestamp(),
            });
          }
          if (savedCharacter.exists) {
            transaction.update(character, {
              'name': name.trim(),
              'avatar': avatar,
              'updatedAt': FieldValue.serverTimestamp(),
            });
          } else {
            transaction.set(character, {
              'ownerId': uid,
              'name': name.trim(),
              'avatar': avatar,
              'level': 1,
              'experience': 0,
              'strength': 1,
              'inventory': <String>[],
              'createdAt': FieldValue.serverTimestamp(),
              'updatedAt': FieldValue.serverTimestamp(),
            });
          }
        })
        .timeout(const Duration(seconds: 20));
  }
}

String errorMessage(Object error) {
  if (error is GoogleSignInException &&
      error.code == GoogleSignInExceptionCode.canceled) {
    return 'Google sign-in was cancelled.';
  }
  if (error is TimeoutException) {
    return 'Could not confirm the save. Check Home before trying again.';
  }
  if (error is FirebaseException) {
    switch (error.code) {
      case 'invalid-credential':
      case 'user-not-found':
      case 'wrong-password':
        return 'Check your email and password.';
      case 'email-already-in-use':
        return 'That email already has an account. Try signing in.';
      case 'weak-password':
        return 'Use a stronger password with at least 6 characters.';
      case 'invalid-email':
        return 'Enter a valid email.';
      case 'permission-denied':
        return 'You cannot access this data. Try signing in again.';
      case 'unavailable':
      case 'network-request-failed':
        return 'Check your connection and try again.';
      case 'too-many-requests':
        return 'Too many tries. Wait a bit and try again.';
    }
  }
  return 'Something went wrong. Please try again.';
}
