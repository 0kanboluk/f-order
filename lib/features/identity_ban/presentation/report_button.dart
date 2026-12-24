import 'package:forder/core/language.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../application/identity_providers.dart';

/// Allows a regular player to submit a no-show report
///
/// The reporting service validates the submission again before
///    writing the report and any resulting ban to Firestore
class ReportButton extends ConsumerStatefulWidget {
  final String matchId;
  final String targetUid;
  final String targetName;

  const ReportButton({
    super.key,
    required this.matchId,
    required this.targetUid,
    required this.targetName,
  });

  @override
  ConsumerState<ReportButton> createState() => _ReportButtonState();
}

class _ReportButtonState extends ConsumerState<ReportButton> {
  bool _busy = false;
  bool _submitted = false;

  /// Confirms and submits a no-show report
  Future<void> _submitReport() async {
    if (_busy || _submitted) return;

    setState(() => _busy = true);

    try {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text(context.words.report),
          content: Text(
            context.words.pick(
              'Report ${widget.targetName} for not attending this match?\n\nFour independent reports trigger a seven-day booking ban.',
              '${widget.targetName} adlı oyuncunun maça gelmediğini bildirmek istiyor musun?\n\nDört farklı oyuncu bildirirse yedi günlük rezervasyon yasağı uygulanır.',
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: Text(context.words.cancel),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: Text(context.words.submit),
            ),
          ],
        ),
      );

      if (confirmed != true || !mounted) return;

      await ref
          .read(reportServiceProvider)
          .reportNoShow(matchId: widget.matchId, targetUid: widget.targetUid);

      if (!mounted) return;

      setState(() => _submitted = true);

      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(context.words.sentReport)));
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              context.words.pick(
                'Report could not be submitted. Check the reporting window and previous reports.',
                'Bildirim gönderilemedi. Bildirim süresini ve önceki bildirimlerini kontrol et.',
              ),
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Displays the reporting action and its submission status
  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: _submitted ? context.words.reported : context.words.report,
      icon: Icon(
        _submitted ? Icons.check_circle : Icons.flag_outlined,
        color: _submitted ? Colors.green : Colors.red,
      ),
      onPressed: _busy || _submitted ? null : _submitReport,
    );
  }
}
