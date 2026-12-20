import 'package:bloodlink/app/router.dart';
import 'package:bloodlink/app/session/session_providers.dart';
import 'package:bloodlink/app/session/session_status.dart';
import 'package:bloodlink/app/shell/app_drawer.dart';
import 'package:bloodlink/core/config/medical_config.dart';
import 'package:bloodlink/core/format/date_format.dart';
import 'package:bloodlink/core/time/clock.dart';
import 'package:bloodlink/core/widgets/empty_state.dart';
import 'package:bloodlink/features/location/presentation/location_providers.dart';
import 'package:bloodlink/features/location/presentation/location_sheet.dart';
import 'package:bloodlink/features/matching/domain/distance_band.dart';
import 'package:bloodlink/features/matching/domain/matcher.dart';
import 'package:bloodlink/features/matching/presentation/match_providers.dart';
import 'package:bloodlink/features/requests/domain/blood_request.dart';
import 'package:bloodlink/features/requests/presentation/request_card.dart';
import 'package:bloodlink/features/requests/presentation/outbox_providers.dart';
import 'package:bloodlink/features/requests/presentation/request_providers.dart';
import 'package:bloodlink/features/responses/presentation/response_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// Requests tab: "For me" (matches) for donors, and "All" open requests.
class RequestsFeedScreen extends ConsumerStatefulWidget {
  const RequestsFeedScreen({super.key});

  @override
  ConsumerState<RequestsFeedScreen> createState() => _RequestsFeedScreenState();
}

class _RequestsFeedScreenState extends ConsumerState<RequestsFeedScreen> {
  bool _forMe = true;

  @override
  Widget build(BuildContext context) {
    final profile = switch (ref.watch(sessionStatusProvider)) {
      SessionReady(:final profile) => profile,
      _ => null,
    };
    final donates = profile?.role.includesDonor ?? false;
    final showForMe = donates && _forMe;

    return Scaffold(
      appBar: AppBar(title: const Text('Requests')),
      drawer: const AppDrawer(),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.go(AppRoutes.newRequest),
        icon: const Icon(Icons.add),
        label: const Text('New request'),
      ),
      body: Column(
        children: [
          const _PendingBanners(),
          const _TripBanners(),
          if (donates)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: Row(
                children: [
                  ChoiceChip(
                    label: const Text('For me'),
                    selected: _forMe,
                    onSelected: (_) => setState(() => _forMe = true),
                  ),
                  const SizedBox(width: 8),
                  ChoiceChip(
                    label: const Text('All'),
                    selected: !_forMe,
                    onSelected: (_) => setState(() => _forMe = false),
                  ),
                ],
              ),
            ),
          Expanded(child: showForMe ? const _ForMeList() : const _AllList()),
        ],
      ),
    );
  }
}

Widget _list(
  BuildContext context,
  List<BloodRequest> requests, {
  required DateTime now,
  required String? myUid,
  required DistanceBand? Function(BloodRequest) bandOf,
}) => ListView.builder(
  padding: const EdgeInsets.only(top: 8, bottom: 96),
  itemCount: requests.length,
  itemBuilder: (context, i) => RequestCard(
    request: requests[i],
    now: now,
    isMine: requests[i].requesterUid == myUid,
    band: bandOf(requests[i]),
    onTap: () => context.go(AppRoutes.requestDetail(requests[i].id)),
  ),
);

class _AllList extends ConsumerWidget {
  const _AllList();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = ref.watch(nowProvider);
    final myUid = ref.watch(authStateProvider).value?.uid;
    final here = ref.watch(myLocationProvider)?.coord;

    return switch (ref.watch(requestFeedProvider)) {
      AsyncData(value: final requests) when requests.isEmpty =>
        const EmptyState(
          icon: Icons.inbox_outlined,
          title: 'No open requests',
          message: 'When someone nearby needs blood, it will appear here.',
        ),
      AsyncData(value: final requests) => _list(
        context,
        requests,
        now: now,
        myUid: myUid,
        bandOf: (r) => here == null || r.location == null
            ? null
            : DistanceBand.fromKm(here.distanceKmTo(r.location!)),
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
    };
  }
}

class _ForMeList extends ConsumerWidget {
  const _ForMeList();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = ref.watch(nowProvider);
    final myUid = ref.watch(authStateProvider).value?.uid;
    final radius = ref.watch(matchRadiusKmProvider);
    final where = ref.watch(myLocationProvider);

    return switch (ref.watch(matchStateProvider)) {
      AsyncData(value: MatchState(:final blocker?, :final eligibleOn)) =>
        switch (blocker) {
          MatchBlocker.noLocation => EmptyState(
            icon: Icons.location_off_outlined,
            title: 'Set your location',
            message:
                'BloodLink needs your location or area to find requests '
                'near you.',
            action: FilledButton(
              onPressed: () => showLocationSheet(context),
              child: const Text('Set location'),
            ),
          ),
          MatchBlocker.unavailable => const EmptyState(
            icon: Icons.pause_circle_outline,
            title: "You're marked unavailable",
            message:
                'Turn on "Available to donate" in the Donate tab to see '
                'matches.',
          ),
          MatchBlocker.notEligible => EmptyState(
            icon: Icons.hourglass_bottom,
            title: eligibleOn == null
                ? 'Not eligible yet'
                : 'Eligible again on ${formatDate(eligibleOn)}',
            message: MedicalConfig.eligibilityDisclaimer,
          ),
          MatchBlocker.noBloodGroup => const EmptyState(
            icon: Icons.bloodtype_outlined,
            title: 'Add your blood group',
            message: 'Matches depend on your blood group.',
          ),
          MatchBlocker.notDonor => const EmptyState(
            icon: Icons.volunteer_activism_outlined,
            title: 'Matches are for donors',
            message: 'See "All" for every open request.',
          ),
        },
      AsyncData(value: MatchState(:final matches)) when matches.isEmpty =>
        EmptyState(
          icon: Icons.inbox_outlined,
          title: 'No matching requests nearby',
          message:
              'Looking within $radius km of '
              '${where?.areaName ?? 'you'}. You can change the radius in '
              'Settings.',
        ),
      AsyncData(value: MatchState(:final matches)) => _list(
        context,
        [for (final m in matches) m.request],
        now: now,
        myUid: myUid,
        bandOf: (r) => matches.firstWhere((m) => m.request.id == r.id).band,
      ),
      AsyncError() => const EmptyState(
        icon: Icons.cloud_off,
        title: 'Could not load matches',
        message: 'Check your connection and try again.',
      ),
      _ => const Center(child: CircularProgressIndicator()),
    };
  }
}

/// The donor's confirmed trips, pinned above the feed.
class _TripBanners extends ConsumerWidget {
  const _TripBanners();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final trips = ref.watch(myActiveTripsProvider);
    if (trips.isEmpty) return const SizedBox.shrink();
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: Column(
        children: [
          for (final trip in trips)
            Card(
              color: scheme.primaryContainer,
              child: ListTile(
                leading: const Icon(Icons.directions_car),
                title: Text(
                  'Your trip to '
                  '${ref.watch(requestProvider(trip.requestId)).value?.hospitalName ?? 'the hospital'}'
                  ' · ${trip.status.label}',
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () =>
                    context.go(AppRoutes.requestDetail(trip.requestId)),
              ),
            ),
        ],
      ),
    );
  }
}

/// Requests saved on this phone while offline.
class _PendingBanners extends ConsumerWidget {
  const _PendingBanners();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final waiting = ref.watch(pendingRequestsProvider).value ?? const [];
    if (waiting.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: Column(
        children: [
          for (final p in waiting)
            Card(
              color: Theme.of(context).colorScheme.tertiaryContainer,
              child: ListTile(
                leading: const Icon(Icons.cloud_upload_outlined),
                title: Text(
                  'Waiting to send · ${p.request.bloodGroup.label} at '
                  '${p.request.hospitalName}',
                ),
                subtitle: const Text(
                  "Sends automatically when you're back online.",
                ),
                trailing: IconButton(
                  tooltip: 'Delete waiting request',
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () =>
                      ref.read(pendingRequestsProvider.notifier).remove(p.id),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
