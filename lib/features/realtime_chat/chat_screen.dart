import 'package:forder/core/language.dart';

import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:material_ui/material_ui.dart';

import 'chat_service.dart';
import 'message_model.dart';

class ChatScreen extends StatefulWidget {
  final String matchId;
  final ChatService? service;
  final String? title;
  const ChatScreen({
    super.key,
    required this.matchId,
    this.service,
    this.title,
  });
  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  late final ChatService service;
  final input = TextEditingController();
  StreamSubscription<User?>? authSub;
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? matchSub,
      profileSub;
  Stream<List<ChatMessage>>? messages;
  Map<String, dynamic>? match, profile;
  Timer? timer;
  String? userId, failure;
  bool busy = false, ready = false;

  @override
  void initState() {
    super.initState();
    service = widget.service ?? ChatService();
    authSub = service.auth.authStateChanges().listen((user) {
      if (!mounted) return;
      if (userId != null && user?.uid != userId) {
        close('Session changed. Reopen chat.');
        return;
      }
      if (user == null) {
        close('Sign in first.');
        return;
      }
      if (userId != null) return;
      userId = user.uid;
      matchSub = service.watchMatch(widget.matchId).listen((s) {
        if (!mounted || failure != null) return;
        if (s.metadata.isFromCache) return;
        match = s.data();
        if (match == null) {
          close('Match not found.');
          return;
        }
        refreshAccess();
      }, onError: (Object e) => close('Match access unavailable.'));
      profileSub = service.watchProfile(user.uid).listen((s) {
        if (!mounted || failure != null) return;
        if (s.metadata.isFromCache) return;
        profile = s.data();
        if (profile == null) {
          close('Complete your profile first.');
          return;
        }
        refreshAccess();
      }, onError: (Object e) => close('Profile access unavailable.'));
    });
    timer = Timer.periodic(const Duration(seconds: 1), (_) => refreshAccess());
  }

  void close(String reason) {
    if (!mounted || failure != null) return;
    setState(() {
      failure = reason;
      ready = false;
      messages = null;
    });
    input.clear();
    matchSub?.cancel();
    profileSub?.cancel();
    timer?.cancel();
  }

  void refreshAccess() {
    if (!mounted ||
        failure != null ||
        match == null ||
        profile == null ||
        userId == null) {
      return;
    }
    if (!service.allowed(match!, profile!, userId!, DateTime.now())) {
      close('Chat closed: match ended or access removed.');
      return;
    }
    if (!ready) {
      setState(() {
        ready = true;
        messages = service.watchMessages(widget.matchId);
      });
    }
  }

  Future<void> send(String text, {bool clear = false}) async {
    if (!ready || busy) return;
    setState(() {
      busy = true;
    });
    try {
      await service.sendMessage(widget.matchId, text);
      if (mounted && clear && input.text == text) input.clear();
    } catch (e) {
      if (mounted && failure == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              e is ArgumentError
                  ? context.words.pick(
                      'Enter 1–500 characters.',
                      '1–500 karakter gir.',
                    )
                  : context.words.pick(
                      'Message could not be sent.',
                      'Mesaj gönderilemedi.',
                    ),
            ),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          busy = false;
        });
      }
    }
  }

  @override
  void dispose() {
    timer?.cancel();
    authSub?.cancel();
    matchSub?.cancel();
    profileSub?.cancel();
    input.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(
        widget.title == null
            ? context.words.chat
            : '${context.words.chat} · ${widget.title}',
      ),
    ),
    body: SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: failure != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(
                      context.words.translated(failure!),
                      textAlign: TextAlign.center,
                    ),
                  ),
                )
              : !ready
              ? const Center(child: CircularProgressIndicator())
              : Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.all(12),
                      child: Text(context.words.temporary),
                    ),
                    Expanded(
                      child: StreamBuilder<List<ChatMessage>>(
                        stream: messages,
                        builder: (context, snapshot) {
                          if (snapshot.hasError) {
                            return Center(child: Text(context.words.chatError));
                          }
                          if (!snapshot.hasData) {
                            return const Center(
                              child: CircularProgressIndicator(),
                            );
                          }
                          final items = snapshot.data!;
                          if (items.isEmpty) {
                            return Center(child: Text(context.words.emptyChat));
                          }
                          return ListView.builder(
                            reverse: true,
                            itemCount: items.length,
                            itemBuilder: (context, index) {
                              final m = items[index];
                              final mine = m.uid == userId;
                              final time = m.createdAt == null
                                  ? context.words.sending
                                  : TimeOfDay.fromDateTime(
                                      m.createdAt!.toLocal(),
                                    ).format(context);
                              return Align(
                                alignment: mine
                                    ? Alignment.centerRight
                                    : Alignment.centerLeft,
                                child: Card(
                                  color: mine
                                      ? Theme.of(context)
                                            .colorScheme
                                            .secondaryContainer
                                      : null,
                                  margin: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 4,
                                  ),
                                  child: Padding(
                                    padding: const EdgeInsets.all(12),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Text(
                                          m.name,
                                          style: Theme.of(context)
                                              .textTheme
                                              .labelMedium,
                                        ),
                                        Text(m.text),
                                        Text(
                                          time,
                                          style: Theme.of(context)
                                              .textTheme
                                              .labelSmall,
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              );
                            },
                          );
                        },
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      child: Wrap(
                        spacing: 6,
                        children: [
                          for (final p in [
                            context.words.atPitch,
                            context.words.coming,
                            context.words.keeper,
                          ])
                            ActionChip(
                              label: Text(p),
                              onPressed: busy ? null : () => send(p),
                            ),
                        ],
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.all(8),
                      child: Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: input,
                              maxLength: 500,
                              decoration: InputDecoration(
                                hintText: context.words.message,
                              ),
                              onSubmitted: (v) => send(v, clear: true),
                            ),
                          ),
                          IconButton(
                            onPressed: busy
                                ? null
                                : () => send(input.text, clear: true),
                            icon: const Icon(Icons.send),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
        ),
      ),
    ),
  );
}
