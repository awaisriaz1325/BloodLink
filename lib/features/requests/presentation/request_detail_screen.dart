import 'package:bloodlink/app/session/session_providers.dart';
import 'package:bloodlink/core/format/date_format.dart';
import 'package:bloodlink/core/time/clock.dart';
import 'package:bloodlink/core/widgets/empty_state.dart';
import 'package:bloodlink/features/location/presentation/location_providers.dart';
import 'package:bloodlink/features/matching/domain/distance_band.dart';
import 'package:bloodlink/features/profile/presentation/blood_group_chips.dart';
import 'package:bloodlink/features/requests/data/firestore_request_repository.dart';
import 'package:bloodlink/features/requests/domain/blood_request.dart';
import 'package:bloodlink/features/requests/presentation/request_card.dart';
import 'package:bloodlink/features/requests/presentation/request_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

class RequestDetailScreen extends ConsumerWidget {
  const RequestDetailScreen({required this.requestId, super.key});

  final String requestId;

  Future<void> _close(
    BuildContext context,
    WidgetRef ref,
    BloodRequest request,
    RequestStatus status,
  ) async {
    final confirmed = status == RequestStatus.expired
        ? true
        : await showDialog<bool>(
            context: context,
            builder: (context) => AlertDialog(
              title: Text(
                status == RequestStatus.fulfilled
                    ? 'Mark as fulfilled?'
                    : 'Cancel this request?',
              ),
              content: const Text(
                'Donors will stop seeing it. You can then post a new request.',
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(context).pop(false),
                  child: const Text('Keep it open'),
                ),
                FilledButton(
                  onPressed: () => Navigator.of(context).pop(true),
                  child: Text(
                    status == RequestStatus.fulfilled
                        ? 'Mark fulfilled'
                        : 'Cancel request',
                  ),
                ),
              ],
            ),
          );
    if (confirmed != true) return;
    await ref.read(requestRepositoryProvider).close(request, status);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final now = ref.watch(nowProvider);
    final myUid = ref.watch(authStateProvider).value?.uid;
    final here = ref.watch(myLocationProvider)?.coord;

    return Scaffold(
      appBar: AppBar(title: const Text('Request')),
      body: switch (ref.watch(requestProvider(requestId))) {
        AsyncData(value: final BloodRequest r) => ListView(
          padding: const EdgeInsets.all(24),
          children: [
            Center(
              child: BloodGroupBadge(
                group: r.bloodGroup,
                size: 112,
                heroTag: r.heroTag,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              '${r.units} ${r.units == 1 ? 'unit' : 'units'} of '
              '${r.bloodGroup.label}',
              style: theme.textTheme.headlineSmall,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Center(child: UrgencyChip(urgency: r.urgency)),
            const SizedBox(height: 24),
            Card(
              child: Column(
                children: [
                  ListTile(
                    leading: const Icon(Icons.local_hospital),
                    title: Text(r.hospitalName),
                    subtitle: const Text('Hospital'),
                  ),
                  if ((here, r.location) case (final a?, final b?))
                    ListTile(
                      leading: const Icon(Icons.near_me_outlined),
                      title: Text(switch (DistanceBand.fromKm(
                        a.distanceKmTo(b),
                      )) {
                        DistanceBand.under2 => 'Under 2 km from you',
                        final band => 'About ${band.label} from you',
                      }),
                    ),
                  ListTile(
                    leading: const Icon(Icons.schedule),
                    title: Text(
                      r.isLiveAt(now)
                          ? r.timeLeftLabel(now)
                          : r.status == RequestStatus.open
                          ? 'Expired'
                          : r.status.label,
                    ),
                    subtitle: Text('Needed by ${formatDateTime(r.expiresAt)}'),
                  ),
                  ListTile(
                    leading: Icon(
                      r.verified ? Icons.verified : Icons.pending_outlined,
                    ),
                    title: Text(
                      r.verified
                          ? 'Verified by hospital staff'
                          : 'Not yet verified by hospital staff',
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            if (r.requesterUid == myUid && r.status == RequestStatus.open) ...[
              if (r.isLapsedAt(now))
                FilledButton(
                  onPressed: () =>
                      _close(context, ref, r, RequestStatus.expired),
                  child: const Text('Close expired request'),
                )
              else ...[
                FilledButton.icon(
                  onPressed: () =>
                      _close(context, ref, r, RequestStatus.fulfilled),
                  icon: const Icon(Icons.check),
                  label: const Text('Mark fulfilled'),
                ),
                const SizedBox(height: 8),
                OutlinedButton(
                  onPressed: () =>
                      _close(context, ref, r, RequestStatus.cancelled),
                  child: const Text('Cancel request'),
                ),
              ],
            ] else if (r.requesterUid != myUid && r.isLiveAt(now))
              const Card(
                child: ListTile(
                  leading: Icon(Icons.info_outline),
                  title: Text('Offering to donate is coming soon'),
                  subtitle: Text(
                    'Contact details stay private until both sides agree.',
                  ),
                ),
              ),
          ],
        ),
        AsyncData() => const EmptyState(
          icon: Icons.search_off,
          title: 'Request not found',
          message: 'It may have been removed.',
        ),
        AsyncError() => const EmptyState(
          icon: Icons.cloud_off,
          title: 'Could not load this request',
          message: 'Check your connection and try again.',
        ),
        _ => const Center(child: CircularProgressIndicator()),
      },
    );
  }
}
