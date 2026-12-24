import 'package:forder/core/language.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/providers.dart';
import '../../application/booking_providers.dart';
import '../../domain/booking_policy.dart';
import '../../domain/match_slot.dart';
import '../../domain/participation.dart';
import '../booking_format.dart';

import 'package:forder/features/identity_ban/presentation/report_button.dart';
import 'package:forder/features/realtime_chat/chat_screen.dart';
import 'package:forder/features/realtime_chat/chat_service.dart';

/// Bottom sheet with live match details. Registered players also see the full
/// roster.
class SlotDetailsSheet extends ConsumerWidget {
  const SlotDetailsSheet({super.key, required this.startTime});

  final DateTime startTime;

  static Future<void> show(BuildContext context, MatchSlot slot) =>
      showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        showDragHandle: true,
        builder: (_) => SlotDetailsSheet(startTime: slot.startTime),
      );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final slotAsync = ref.watch(slotProvider(startTime));
    final uid = ref.watch(bookingUidProvider);
    final now = ref.watch(nowProvider).value ?? DateTime.now();
    final theme = Theme.of(context);

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.6,
      maxChildSize: 0.95,
      builder: (context, controller) => slotAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(
          child: Text(
            context.words.pick('Could not load match.', 'Maç yüklenemedi.'),
          ),
        ),
        data: (slot) {
          final isMember = uid != null && slot.hasPlayer(uid);
          final chatOpen = isMember && now.isBefore(slot.endTime);
          return ListView(
            controller: controller,
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
            children: [
              Text(
                BookingFormat.timeRange(slot.startTime, slot.endTime),
                style: theme.textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
              Text(
                BookingFormat.dayLong(
                  context.words.code,
                  BookingFormat.pitchDay(slot.startTime),
                ),
              ),
              const SizedBox(height: 16),
              _InfoRow(
                icon: Icons.sports_soccer,
                text: context.words.pick(
                  'Regular players: ${slot.regularCount}/${slot.regularCapacity}',
                  'Asil oyuncular: ${slot.regularCount}/${slot.regularCapacity}',
                ),
              ),
              _InfoRow(
                icon: Icons.event_seat,
                text: context.words.pick(
                  'Substitutes: ${slot.substituteCount}/${slot.substituteCapacity}',
                  'Yedekler: ${slot.substituteCount}/${slot.substituteCapacity}',
                ),
              ),
              _InfoRow(
                icon: Icons.timer_outlined,
                text: context.words.pick(
                  'Arrive by ${BookingFormat.time(slot.startTime.subtract(BookingPolicy.arrivalLeadTime))} (10 minutes before kickoff)',
                  'En geç ${BookingFormat.time(slot.startTime.subtract(BookingPolicy.arrivalLeadTime))} itibarıyla sahada ol (maçtan 10 dakika önce)',
                ),
              ),
              _InfoRow(
                icon: Icons.block,
                text: slot.isCancellationAllowed(now)
                    ? context.words.pick(
                        'Cancellation open until ${BookingFormat.time(slot.startTime.subtract(BookingPolicy.cancellationCutoff))}',
                        'Son iptal saati: ${BookingFormat.time(slot.startTime.subtract(BookingPolicy.cancellationCutoff))}',
                      )
                    : context.words.closed,
              ),
              if (chatOpen) ...[
                const SizedBox(height: 12),
                FilledButton.icon(
                  onPressed: () {
                    final chatService = ChatService(
                      auth: ref.read(firebaseAuthProvider),
                      firestore: ref.read(firestoreProvider),
                      clock: ref.read(clockProvider),
                    );
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => ChatScreen(
                          matchId: slot.matchId,
                          service: chatService,
                          title: BookingFormat.timeRange(
                            slot.startTime,
                            slot.endTime,
                          ),
                        ),
                      ),
                    );
                  },
                  icon: const Icon(Icons.chat_bubble_outline),
                  label: Text(context.words.openChat),
                ),
              ],
              const Divider(height: 32),
              if (!slot.isPersisted || slot.totalCount == 0)
                Text(context.words.emptySlot)
              else if (!isMember)
                Text(
                  context.words.pick(
                    'The roster is visible only to players registered for this match.',
                    'Kadroyu yalnızca bu maça kayıtlı oyuncular görebilir.',
                  ),
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                )
              else
                _Roster(
                  matchId: slot.matchId,
                  myUid: uid,
                  canReport:
                      slot.isRegular(uid) && slot.isReportingWindowOpen(now),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _Roster extends ConsumerWidget {
  const _Roster({
    required this.matchId,
    required this.myUid,
    required this.canReport,
  });

  final String matchId;
  final String myUid;

  /// Reporting is available only to regular players
  ///    during the allowed reporting window
  final bool canReport;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final rosterAsync = ref.watch(rosterProvider(matchId));
    final theme = Theme.of(context);

    return rosterAsync.when(
      loading: () => const Padding(
        padding: EdgeInsets.all(24),
        child: Center(child: CircularProgressIndicator()),
      ),
      error: (e, _) => Text(
        context.words.pick('Could not load roster.', 'Kadro yüklenemedi.'),
      ),
      data: (roster) {
        final regulars = roster.where((p) => p.isRegular).toList();
        final subs = roster.where((p) => p.isSubstitute).toList();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(context.words.squad, style: theme.textTheme.titleMedium),
            for (final (i, p) in regulars.indexed)
              _PlayerTile(
                index: i + 1,
                player: p,
                isMe: p.userId == myUid,
                reportButton: canReport && p.userId != myUid
                    ? ReportButton(
                        key: ValueKey('${matchId}_${myUid}_${p.userId}'),
                        matchId: matchId,
                        targetUid: p.userId,
                        targetName: p.fullName,
                      )
                    : null,
              ),
            if (subs.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(context.words.subs, style: theme.textTheme.titleMedium),
              for (final (i, p) in subs.indexed)
                _PlayerTile(index: i + 1, player: p, isMe: p.userId == myUid),
            ],
          ],
        );
      },
    );
  }
}

class _PlayerTile extends StatelessWidget {
  const _PlayerTile({
    required this.index,
    required this.player,
    required this.isMe,
    this.reportButton,
  });

  final int index;
  final Participation player;
  final bool isMe;

  /// Optional no-show reporting action.
  final Widget? reportButton;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      dense: true,
      contentPadding: EdgeInsets.zero,
      leading: CircleAvatar(
        radius: 14,
        backgroundColor: player.isRegular ? null : Colors.orange.shade100,
        child: Text('$index', style: const TextStyle(fontSize: 12)),
      ),
      title: Text(
        isMe
            ? context.words.pick(
                '${player.fullName} (you)',
                '${player.fullName} (sen)',
              )
            : player.fullName,
      ),
      trailing: reportButton,
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Row(
      children: [
        Icon(icon, size: 18),
        const SizedBox(width: 10),
        Expanded(child: Text(text)),
      ],
    ),
  );
}
