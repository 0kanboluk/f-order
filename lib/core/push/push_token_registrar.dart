import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers.dart';

/// Stores the device's FCM token at `fcm_tokens/{uid}` so the
/// `notifyPromotedSubstitutes` Cloud Function can tell a substitute
/// "You are promoted to the regular squad!" (activity diagram AD-02).
///
/// Watching this provider keeps registration alive for the signed-in user.
final pushTokenRegistrarProvider = Provider<void>((ref) {
  // Web has no push service worker or notification sender on Spark.
  if (kIsWeb) return;
  final uid = ref.watch(authUidProvider).value;
  if (uid == null) return;

  final db = ref.watch(firestoreProvider);
  final doc = db.collection('fcm_tokens').doc(uid);

  Future<void> save(String? token) async {
    if (token == null) return;
    await doc.set({
      'tokens': FieldValue.arrayUnion([token]),
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  StreamSubscription<String>? sub;
  Future<void> register() async {
    try {
      final messaging = FirebaseMessaging.instance;
      await messaging.requestPermission();
      await save(await messaging.getToken());
      sub = messaging.onTokenRefresh.listen(save);
    } catch (e) {
      // Push is best-effort: simulators / emulators may not support it.
      debugPrint('FCM registration skipped: $e');
    }
  }

  unawaited(register());
  ref.onDispose(() => sub?.cancel());
});
