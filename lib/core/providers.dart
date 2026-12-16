import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Shared infrastructure providers. Override them in tests.

final firebaseAuthProvider =
    Provider<FirebaseAuth>((ref) => FirebaseAuth.instance);

final firestoreProvider =
    Provider<FirebaseFirestore>((ref) => FirebaseFirestore.instance);

/// Injectable clock — override with a fixed time in tests / demos.
final clockProvider = Provider<DateTime Function()>((ref) => DateTime.now);

/// "Now", refreshed every 15 seconds so time-based UI (match status, open /
/// closed windows, ban countdowns) updates without user interaction.
final nowProvider = StreamProvider<DateTime>((ref) {
  final clock = ref.watch(clockProvider);
  final controller = StreamController<DateTime>();
  controller.add(clock());
  final timer = Timer.periodic(
    const Duration(seconds: 15),
    (_) => controller.add(clock()),
  );
  ref.onDispose(() {
    timer.cancel();
    controller.close();
  });
  return controller.stream;
});

/// Current Firebase Auth user id, or null when signed out.
final authUidProvider = StreamProvider<String?>((ref) {
  return ref
      .watch(firebaseAuthProvider)
      .authStateChanges()
      .map((user) => user?.uid);
});
