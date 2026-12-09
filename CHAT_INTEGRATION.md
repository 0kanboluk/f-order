# F-order real-time communications contribution
This is a mergeable source overlay, not a replacement Flutter project. It does not include a main.dart, firebase_options.dart, pubspec.yaml or a competing calendar. Keep the working project intact and test on a branch first.

## Install into your existing forder_application
1. Back up project and existing rules. Copy `lib/features/realtime_chat/` and `lib/database/database_paths.dart` into corresponding locations. Copy `test/chat_validator_test.dart` into test. Copy tests directory into a separate test workspace or merge carefully (existing test files may have same names). Keep your current main.dart and Firebase config.
2. Existing firebase_core, firebase_auth and cloud_firestore dependencies are sufficient. No new runtime dependencies. Run `flutter pub get` then `dart format lib/features/realtime_chat lib/database test/chat_validator_test.dart` and `flutter analyze`.
3. To try with the existing app, add `import 'features/realtime_chat/chat_screen.dart';` to main.dart. Find the existing navigation call that opens `Chat(id: ..., end: ...)`; replace only that constructor with `ChatScreen(matchId: ...)` using the same ID expression. Do not delete the old class until verified. `example/open_chat.dart` shows the generic invocation. Teammates can invoke it from any screen.
4. Review proposed firestore.rules with teammates. It is the previous Spark rules with admin enabled check tightened. Existing live rules already support chat; no deployment necessary for initial smoke test if they match the original. Test proposed rules in emulator before publishing. Do not change production rules to allow all. If deploying after review, specify the actual project ID explicitly: `firebase deploy --only firestore:rules --project YOUR_PROJECT_ID`.
5. Run `flutter run -d chrome`. Use two distinct browser profiles or Chrome and Edge sessions to sign in with two accounts. Book the same future slot, open chat from both, send both ways. Verify messages in Firestore. Third unbooked account must be denied; cancellation must remove access. Test expiration with emulator fixture, not by editing live matches. Admin cleanup can be invoked as `ChatCleanupService(ChatService()).deleteExpiredMessages(matchId)` from an authorized admin screen; no cleanup button is injected into teammates' UI.

## Automated verification (local only)
From Flutter project root: `flutter test test/chat_validator_test.dart` (10 cases). Then `npm --prefix tests install`. Use the supplied firebase.json and firestore.rules in a clean local test directory or agreed project root. Run:

```
firebase emulators:exec --project demo-forder-spark --only firestore "npm --prefix tests run chat"
firebase emulators:exec --project demo-forder-spark --only auth,firestore "npm --prefix tests run integration"
firebase emulators:exec --project demo-forder-spark --only firestore "npm --prefix tests run chat-load"
```

The second command runs the carried-over shared integration suite, including real Auth emulator registration, booking and reporting. The first runs seven chat-specific integration groups with simulated authenticated identities. The last measures 20 sequential send-to-peer-listener latency samples, exports tests/results/chat-latency.csv; it is not a concurrent load or production latency measurement. Record measured values, not targets. D4's full project also needs a concurrent performance test (retain your team's booking load script). Java and Firebase CLI are required locally only. The scripts clear emulator data; use only the isolated demo project. Never run against production.

## Merge contract
Only pass the actual Firestore match document ID to `ChatScreen(matchId: id)`. Use the shared schema in DATABASE_SCHEMA.md. The chat module is UI-independent at service level, and inherits the host Material theme. It checks profile/membership, listens to match changes, closes at expiry and unsubscribes on disposal. The service uses server reads before send and Firestore rules remain authoritative. The client timer uses device time; a wrong clock may close early/late, and offline clients cannot get fresh authorization. No guarantee of deleting previously cached/copied messages. Admin cleanup is explicit and paged. Latest 100 messages only.

## GitHub
Create a feature branch in the actual team repository. Add only your new feature files, database path helper, chat test, documentation, and agreed shared Firebase/test changes. Do not stage main.dart or teammates' files wholesale. The example is optional. Do not commit node_modules, build, .dart_tool, credentials or test data. Open a PR and agree schema before merging.

## Verification limits
This package is extracted from the prior Spark source but includes new code; it is not a verified release. Local environment lacks Dart/Flutter, Firebase CLI and emulator dependencies; npm registry DNS lookup failed. JavaScript syntax and ZIP checks are not runtime tests. Run the tests above and the two-device smoke test before declaring success. The team's repository was not inspected, so compatibility depends on the agreed contract. No paid services were introduced.
