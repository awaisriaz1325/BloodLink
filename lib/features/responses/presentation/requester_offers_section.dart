import 'package:bloodlink/features/matching/domain/distance_band.dart';
import 'package:bloodlink/features/profile/data/firestore_profile_repository.dart';
import 'package:bloodlink/features/profile/domain/user_profile.dart';
import 'package:bloodlink/features/requests/domain/blood_request.dart';
import 'package:bloodlink/features/responses/data/firestore_response_repository.dart';
import 'package:bloodlink/features/responses/domain/donor_response.dart';
import 'package:bloodlink/features/responses/presentation/contact_actions.dart';
import 'package:bloodlink/features/responses/presentation/response_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Every offer on a request. Firestore lets only its requester read these.
final requestResponsesProvider =
    StreamProvider.family<List<DonorResponse>, String>(
      (ref, requestId) =>
          ref.watch(responseRepositoryProvider).watchResponses(requestId),
    );

/// "None covered yet", "1 of 3 units covered" or "All units covered".
String unitsCoveredLabel(int covered, int units) {
  if (covered <= 0) return 'None covered yet';
  if (covered >= units) return 'All units covered';
  return '$covered of $units units covered';
}

/// Statuses that count towards the units the request needs.
bool _covers(DonorResponse r) =>
    r.isActive || r.status == ResponseStatus.donated;

/// "~2–5 km away · about 8 min": a band and an estimate, never a position.
String liveTripLabel(DistanceBand band, int? etaMinutes) {
  final where = band == DistanceBand.under2
      ? 'Under 2 km away'
      : '~${band.label} away';
  return etaMinutes == null ? where : '$where · about $etaMinutes min';
}

/// Sort order: what needs the requester's attention comes first.
int _rank(DonorResponse r) => switch (r.status) {
  ResponseStatus.arrived => 0,
  ResponseStatus.enRoute => 1,
  ResponseStatus.confirmed => 2,
  ResponseStatus.offered => 3,
  ResponseStatus.donated => 4,
  ResponseStatus.declined || ResponseStatus.cancelled => 5,
};

/// The requester's side of their own request: offers to confirm or
/// decline, the confirmed donors' numbers, live status and wrap-up.
class RequesterOffersSection extends ConsumerStatefulWidget {
  const RequesterOffersSection({
    required this.request,
    required this.me,
    super.key,
  });

  final BloodRequest request;
  final UserProfile me;

  @override
  ConsumerState<RequesterOffersSection> createState() =>
      _RequesterOffersSectionState();
}

class _RequesterOffersSectionState
    extends ConsumerState<RequesterOffersSection> {
  String? _problem;
  final _busy = <String>{};

  Future<void> _run(String donorUid, Future<void> Function() action) async {
    setState(() {
      _busy.add(donorUid);
      _problem = null;
    });
    try {
      await action();
    } on Object {
      if (mounted) {
        setState(() => _problem = 'That did not go through. Try again.');
      }
    } finally {
      if (mounted) setState(() => _busy.remove(donorUid));
    }
  }

  Future<void> _confirm(DonorResponse r) => _run(r.donorUid, () async {
    final me = widget.me;
    final phone = await ref.read(profileRepositoryProvider).readPhone(me.uid);
    if (phone == null || phone.isEmpty) {
      if (mounted) {
        setState(
          () => _problem = 'Add your phone number in your profile first',
        );
      }
      return;
    }
    await ref
        .read(responseRepositoryProvider)
        .confirm(
          r,
          requesterUid: me.uid,
          myContact: ContactCard(
            name: me.displayName.trim().split(RegExp(r'\s+')).first,
            phone: phone,
          ),
        );
  });

  Future<void> _cancel(DonorResponse r) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Cancel ${r.donorName}?'),
        content: const Text(
          'They will see that they are no longer needed, and your numbers '
          'will be hidden again.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Keep'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Cancel donor'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await _run(
      r.donorUid,
      () => ref.read(responseRepositoryProvider).cancel(r, Side.requester),
    );
  }

  String _statusLine(DonorResponse r) => switch (r.status) {
    ResponseStatus.offered => 'Wants to help',
    ResponseStatus.confirmed => 'Confirmed',
    ResponseStatus.enRoute => switch (r.liveBand) {
      final band? => liveTripLabel(band, r.etaMinutes),
      null => 'On the way',
    },
    ResponseStatus.arrived => 'Arrived',
    ResponseStatus.donated => 'Donated',
    ResponseStatus.declined => 'Declined',
    ResponseStatus.cancelled =>
      r.cancelledBy == Side.donor ? 'Cancelled by the donor' : 'Cancelled',
  };

  Widget _tile(DonorResponse r) {
    final busy = _busy.contains(r.donorUid);
    final contact = r.contactsVisible
        ? ref
              .watch(
                contactProvider((
                  requestId: r.requestId,
                  donorUid: r.donorUid,
                  ofUid: r.donorUid,
                )),
              )
              .value
        : null;
    return Card(
      key: ValueKey('offer-${r.donorUid}'),
      child: Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ListTile(
              leading: Icon(switch (r.status) {
                ResponseStatus.enRoute => Icons.directions_car,
                ResponseStatus.arrived => Icons.where_to_vote,
                ResponseStatus.donated => Icons.favorite,
                ResponseStatus.declined ||
                ResponseStatus.cancelled => Icons.remove_circle_outline,
                _ => Icons.volunteer_activism_outlined,
              }),
              title: Text(
                '${r.donorName} · ${r.bloodGroup.label} · '
                '${r.offerBand.label}',
              ),
              subtitle: Text(_statusLine(r)),
            ),
            if (contact != null && r.isActive)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: ContactActions(contact: contact, role: 'Donor'),
              ),
            if (r.status == ResponseStatus.offered)
              OverflowBar(
                alignment: MainAxisAlignment.end,
                spacing: 8,
                children: [
                  TextButton(
                    onPressed: busy
                        ? null
                        : () => _run(
                            r.donorUid,
                            () =>
                                ref.read(responseRepositoryProvider).decline(r),
                          ),
                    child: const Text('Decline'),
                  ),
                  FilledButton(
                    onPressed: busy ? null : () => _confirm(r),
                    child: const Text('Confirm'),
                  ),
                ],
              ),
            if (r.isActive)
              OverflowBar(
                alignment: MainAxisAlignment.end,
                spacing: 8,
                children: [
                  TextButton(
                    onPressed: busy ? null : () => _cancel(r),
                    child: const Text('Cancel donor'),
                  ),
                  FilledButton.icon(
                    onPressed: busy
                        ? null
                        : () => _run(
                            r.donorUid,
                            () => ref
                                .read(responseRepositoryProvider)
                                .setStatus(r, ResponseStatus.donated),
                          ),
                    icon: const Icon(Icons.check),
                    label: const Text('Donation done'),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final offers = ref.watch(requestResponsesProvider(widget.request.id));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Offers', style: theme.textTheme.titleMedium),
        const SizedBox(height: 4),
        ...switch (offers) {
          AsyncData(:final value) => [
            Text(
              unitsCoveredLabel(
                value.where(_covers).length,
                widget.request.units,
              ),
            ),
            const SizedBox(height: 8),
            if (value.isEmpty)
              const Card(
                child: ListTile(
                  leading: Icon(Icons.hourglass_empty),
                  title: Text('No offers yet'),
                  subtitle: Text(
                    'Matching donors nearby are alerted while their app is '
                    'open.',
                  ),
                ),
              ),
            for (final r in [
              ...value,
            ]..sort((a, b) => _rank(a).compareTo(_rank(b))))
              _tile(r),
          ],
          AsyncError() => [
            const Text('Could not load offers. Check your connection.'),
          ],
          _ => [const Center(child: CircularProgressIndicator())],
        },
        if (_problem case final problem?) ...[
          const SizedBox(height: 8),
          Text(
            problem,
            style: TextStyle(color: theme.colorScheme.error),
            textAlign: TextAlign.center,
          ),
        ],
      ],
    );
  }
}
