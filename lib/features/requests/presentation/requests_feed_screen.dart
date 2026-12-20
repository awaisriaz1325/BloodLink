import 'package:bloodlink/app/router.dart';
import 'package:bloodlink/app/session/session_providers.dart';
import 'package:bloodlink/app/shell/app_drawer.dart';
import 'package:bloodlink/core/time/clock.dart';
import 'package:bloodlink/core/widgets/empty_state.dart';
import 'package:bloodlink/features/requests/presentation/request_card.dart';
import 'package:bloodlink/features/requests/presentation/request_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// Requests tab: live list of open requests.
class RequestsFeedScreen extends ConsumerWidget {
  const RequestsFeedScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final feed = ref.watch(requestFeedProvider);
    final now = ref.watch(nowProvider);
    final myUid = ref.watch(authStateProvider).value?.uid;

    return Scaffold(
      appBar: AppBar(title: const Text('Requests')),
      drawer: const AppDrawer(),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.go(AppRoutes.newRequest),
        icon: const Icon(Icons.add),
        label: const Text('New request'),
      ),
      body: switch (feed) {
        AsyncData(value: final requests) when requests.isEmpty =>
          const EmptyState(
            icon: Icons.inbox_outlined,
            title: 'No open requests',
            message: 'When someone nearby needs blood, it will appear here.',
          ),
        AsyncData(value: final requests) => ListView.builder(
          padding: const EdgeInsets.only(top: 8, bottom: 96),
          itemCount: requests.length,
          itemBuilder: (context, i) => RequestCard(
            request: requests[i],
            now: now,
            isMine: requests[i].requesterUid == myUid,
            onTap: () => context.go(AppRoutes.requestDetail(requests[i].id)),
          ),
        ),
        AsyncError() => EmptyState(
          icon: Icons.cloud_off,
          title: 'Could not load requests',
          message: 'Check your connection and try again.',
          action: FilledButton(
            onPressed: () => ref.invalidate(openRequestsProvider),
            child: const Text('Try again'),
          ),
        ),
        _ => const Center(child: CircularProgressIndicator()),
      },
    );
  }
}
