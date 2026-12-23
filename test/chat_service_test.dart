import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forder/features/realtime_chat/chat_service.dart';

void main() {
  test('Chat reads chatMessages without private profile fields', () async {
    final db = FakeFirebaseFirestore();
    final service = ChatService(firestore: db);
    final now = Timestamp.now();
    await db.collection('match_slots/m/chatMessages').add({
      'uid': 'u1',
      'name': 'Test Player',
      'text': 'Hello',
      'createdAt': now,
      'expiresAt': now,
    });
    expect((await service.watchMessages('m').first).single.text, 'Hello');
  });

  test('ChatService.allowed checks unified users and match_slots schema', () {
    final end = DateTime.utc(2026, 12, 20, 19, 0);
    final beforeEnd = end.subtract(const Duration(minutes: 15));
    final service = ChatService(
      firestore: FakeFirebaseFirestore(),
      clock: () => beforeEnd,
    );

    final match = {
      'regularPlayerIds': ['u1'],
      'substitutePlayerIds': ['u2'],
      'endTime': Timestamp.fromDate(end),
    };
    final activeProfile = {'isActive': true};
    final inactiveProfile = {'isActive': false};

    expect(service.allowed(match, activeProfile, 'u1', beforeEnd), isTrue);
    expect(service.allowed(match, activeProfile, 'u2', beforeEnd), isTrue);
    expect(service.allowed(match, activeProfile, 'u3', beforeEnd), isFalse);
    expect(service.allowed(match, inactiveProfile, 'u1', beforeEnd), isFalse);
    expect(service.allowed(match, activeProfile, 'u1', end), isFalse);
  });
}
