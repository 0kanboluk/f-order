import 'package:flutter_test/flutter_test.dart';
import 'package:forder/features/realtime_chat/chat_validator.dart';

void main() {
  test('trims valid text', () => expect(validateChatText(' hello '), 'hello'));
  test('rejects blank text', () => expect(() => validateChatText('   '), throwsArgumentError));
  test('accepts boundary', () => expect(validateChatText(List.filled(500, 'a').join()).length, 500));
  test('rejects oversized text', () => expect(() => validateChatText(List.filled(501, 'a').join()), throwsArgumentError));
  final end = DateTime.utc(2026, 12, 16, 20);
  bool allowed(String uid, {bool active = true, DateTime? now}) => chatAllowed(active: active, uid: uid, regular: ['a'], subs: ['b'], end: end, now: now ?? end.subtract(const Duration(minutes: 1)));
  test('regular admitted', () => expect(allowed('a'), isTrue));
  test('substitute admitted', () => expect(allowed('b'), isTrue));
  test('outsider denied', () => expect(allowed('c'), isFalse));
  test('inactive denied', () => expect(allowed('a', active: false), isFalse));
  test('expired denied at exact boundary', () => expect(allowed('a', now: end), isFalse));
  test('anonymous denied', () => expect(allowed(''), isFalse));
}
