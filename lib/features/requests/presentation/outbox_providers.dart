import 'dart:async';

import 'package:bloodlink/core/network/connectivity_service.dart';
import 'package:bloodlink/core/time/clock.dart';
import 'package:bloodlink/features/requests/data/firestore_request_repository.dart';
import 'package:bloodlink/features/requests/domain/blood_request.dart';
import 'package:bloodlink/features/requests/domain/outbox_sync.dart';
import 'package:bloodlink/features/requests/domain/pending_request_store.dart';
import 'package:bloodlink/features/requests/domain/request_poster.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Requests waiting on this phone, for the feed's "Waiting to send" cards.
class PendingRequestsController extends AsyncNotifier<List<PendingRequest>> {
  @override
  Future<List<PendingRequest>> build() =>
      ref.watch(pendingRequestStoreProvider).all();

  Future<void> add(NewRequest request) async {
    await ref
        .read(pendingRequestStoreProvider)
        .add(request, at: ref.read(clockProvider)());
    ref.invalidateSelf();
  }

  Future<void> remove(int id) async {
    await ref.read(pendingRequestStoreProvider).remove(id);
    ref.invalidateSelf();
  }
}

final pendingRequestsProvider =
    AsyncNotifierProvider<PendingRequestsController, List<PendingRequest>>(
      PendingRequestsController.new,
    );

/// What happened to waiting requests, shown as snack bars.
final outboxMessagesProvider = Provider<StreamController<String>>((ref) {
  final controller = StreamController<String>.broadcast();
  ref.onDispose(controller.close);
  return controller;
});

final outboxSyncProvider = Provider<OutboxSync>(
  (ref) => OutboxSync(
    store: ref.watch(pendingRequestStoreProvider),
    poster: RequestPoster(ref.watch(requestRepositoryProvider)),
    clock: ref.watch(clockProvider),
    onMessage: ref.watch(outboxMessagesProvider).add,
  ),
);

/// Sends waiting requests at start and whenever the phone comes online,
/// and shows what happened.
class OutboxHost extends ConsumerStatefulWidget {
  const OutboxHost({required this.child, super.key});

  final Widget child;

  @override
  ConsumerState<OutboxHost> createState() => _OutboxHostState();
}

class _OutboxHostState extends ConsumerState<OutboxHost> {
  StreamSubscription<bool>? _online;
  StreamSubscription<String>? _messages;

  @override
  void initState() {
    super.initState();
    _messages = ref.read(outboxMessagesProvider).stream.listen((message) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
    });
    _online = ref
        .read(connectivityServiceProvider)
        .changes()
        .where((online) => online)
        .listen((_) => _flush());
    unawaited(_flushIfOnline());
  }

  Future<void> _flushIfOnline() async {
    if (await ref.read(connectivityServiceProvider).isOnline()) {
      await _flush();
    }
  }

  Future<void> _flush() async {
    await ref.read(outboxSyncProvider).flush();
    if (mounted) ref.invalidate(pendingRequestsProvider);
  }

  @override
  void dispose() {
    unawaited(_online?.cancel());
    unawaited(_messages?.cancel());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
