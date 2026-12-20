import 'package:bloodlink/features/admin/data/firestore_admin_repository.dart';
import 'package:bloodlink/features/admin/domain/report.dart';
import 'package:bloodlink/features/requests/domain/blood_request.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// App bar action on someone else's request: pick a reason, send it to
/// the admin queue. Reasons only, never free text.
class ReportButton extends ConsumerWidget {
  const ReportButton({required this.request, required this.myUid, super.key});

  final BloodRequest request;
  final String myUid;

  @override
  Widget build(BuildContext context, WidgetRef ref) => IconButton(
    tooltip: 'Report this request',
    icon: const Icon(Icons.outlined_flag),
    onPressed: () async {
      final reason = await showDialog<ReportReason>(
        context: context,
        builder: (context) => SimpleDialog(
          title: const Text('Report this request'),
          children: [
            for (final r in ReportReason.values)
              SimpleDialogOption(
                onPressed: () => Navigator.pop(context, r),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Text(r.title),
                ),
              ),
          ],
        ),
      );
      if (reason == null || !context.mounted) return;
      final messenger = ScaffoldMessenger.of(context);
      try {
        await ref
            .read(adminRepositoryProvider)
            .report(requestId: request.id, reporterUid: myUid, reason: reason);
        messenger.showSnackBar(
          const SnackBar(content: Text('Thanks. An admin will review it.')),
        );
      } on Object {
        messenger.showSnackBar(
          const SnackBar(
            content: Text(
              'Could not send the report. You may have reported this '
              'request already.',
            ),
          ),
        );
      }
    },
  );
}
