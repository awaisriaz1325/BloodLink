import 'package:bloodlink/features/requests/domain/pending_request_store.dart';
import 'package:bloodlink/features/requests/domain/request_poster.dart';

/// Sends requests saved while offline, oldest first.
class OutboxSync {
  OutboxSync({
    required this.store,
    required this.poster,
    required this.clock,
    required this.onMessage,
  });

  final PendingRequestStore store;
  final RequestPoster poster;
  final DateTime Function() clock;

  /// Tells the user what happened to a waiting request.
  final void Function(String message) onMessage;

  /// Less time than this left: not worth posting any more.
  static const Duration minTimeLeft = Duration(minutes: 15);

  Future<void>? _running;

  /// Safe to call often: overlapping calls share one run.
  Future<void> flush() => _running ??= _flush().whenComplete(() {
    _running = null;
  });

  Future<void> _flush() async {
    for (final pending in await store.all()) {
      final r = pending.request;
      final now = clock();
      if (r.expiresAt.isBefore(now.add(minTimeLeft))) {
        await store.remove(pending.id);
        onMessage(
          'Your request for ${r.hospitalName} expired before it could be '
          'sent.',
        );
        continue;
      }
      final PostOutcome outcome;
      try {
        outcome = await poster.post(r, now: now);
      } on Object {
        continue; // Kept for the next try.
      }
      await store.remove(pending.id);
      switch (outcome) {
        case Posted():
          onMessage('Your request for ${r.hospitalName} was sent.');
        case AlreadySent():
          break;
        case AlreadyOpen():
          onMessage(
            'Your request for ${r.hospitalName} was not sent: you already '
            'have an open request.',
          );
      }
    }
  }
}
