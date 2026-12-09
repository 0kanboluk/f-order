String validateChatText(String raw) {
  final text = raw.trim();
  if (text.isEmpty || text.length > 500) {
    throw ArgumentError('Message must contain 1–500 characters.');
  }
  return text;
}

bool chatAllowed({required bool active, required String uid,
  required List<String> regular, required List<String> subs,
  required DateTime end, required DateTime now}) =>
    active && uid.isNotEmpty && (regular.contains(uid) || subs.contains(uid)) && now.isBefore(end);
