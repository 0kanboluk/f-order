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
          title: const Text('Report no-show'),
          content: Text(
            'Report ${widget.targetName} for not attending this match?\n\n'
            'Four independent reports trigger a seven-day booking ban.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Submit report'),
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

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Report submitted successfully')),
      );
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Report could not be submitted. '
              'Check the reporting window and previous reports.',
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
      tooltip: _submitted ? 'Report submitted' : 'Report no-show',
      icon: Icon(
        _submitted ? Icons.check_circle : Icons.flag_outlined,
        color: _submitted ? Colors.green : Colors.red,
      ),
      onPressed: _busy || _submitted ? null : _submitReport,
    );
  }
}
