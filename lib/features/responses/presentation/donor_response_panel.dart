import 'package:bloodlink/app/session/session_providers.dart';
import 'package:bloodlink/app/session/session_status.dart';
import 'package:bloodlink/core/config/medical_config.dart';
import 'package:bloodlink/core/format/date_format.dart';
import 'package:bloodlink/core/time/clock.dart';
import 'package:bloodlink/features/location/presentation/location_providers.dart';
import 'package:bloodlink/features/matching/domain/distance_band.dart';
import 'package:bloodlink/features/matching/domain/eligibility.dart';
import 'package:bloodlink/features/profile/data/firestore_profile_repository.dart';
import 'package:bloodlink/features/profile/domain/user_profile.dart';
import 'package:bloodlink/features/requests/domain/blood_request.dart';
import 'package:bloodlink/features/responses/data/firestore_response_repository.dart';
import 'package:bloodlink/features/responses/domain/donor_response.dart';
import 'package:bloodlink/features/responses/presentation/contact_actions.dart';
import 'package:bloodlink/features/responses/presentation/response_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The donor's side of a request: offer, wait, reach the requester, travel,
/// arrive. Shown on someone else's request only.
class DonorResponsePanel extends ConsumerStatefulWidget {
  const DonorResponsePanel({required this.request, super.key});

  final BloodRequest request;

  static const consentNote =
      'Your number is shared only if the requester confirms you.';

  @override
  ConsumerState<DonorResponsePanel> createState() => _DonorResponsePanelState();
}

class _DonorResponsePanelState extends ConsumerState<DonorResponsePanel> {
  String? _problem;
  bool _busy = false;

  BloodRequest get _request => widget.request;

  /// Why this donor can't offer right now, or null if they can.
  String? _blocker(UserProfile me, DateTime now) {
    final group = me.bloodGroup;
    if (group == null ||
        !MedicalConfig.canGiveRedCells(group, _request.bloodGroup)) {
      return "Your blood group can't be given for this request.";
    }
    if (!me.available) {
      return "You're marked unavailable. Change it on the Donate tab.";
    }
    if (!isEligibleOn(me.lastDonationAt, now)) {
      final next = nextEligibleDate(me.lastDonationAt)!;
      return 'You can donate again on ${formatDate(next)}.';
    }
    return null;
  }

  Future<void> _run(Future<void> Function() action) async {
    setState(() {
      _busy = true;
      _problem = null;
    });
    try {
      await action();
    } on Object {
      if (mounted) {
        setState(() => _problem = 'That did not go through. Try again.');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _offer(UserProfile me) async {
    final here = ref.read(myLocationProvider)?.coord;
    final there = _request.location;
    if (here == null || there == null) {
      setState(
        () => _problem =
            'Set your location first, so the requester knows roughly how '
            'far you are.',
      );
      return;
    }
    await _run(() async {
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
          .offer(
            request: _request,
            donorUid: me.uid,
            donorName: _firstName(me.displayName),
            bloodGroup: me.bloodGroup!,
            band: DistanceBand.fromKm(here.distanceKmTo(there)),
            myContact: ContactCard(name: me.displayName, phone: phone),
          );
      await ref.read(offeredRequestIdsProvider.notifier).add(_request.id);
    });
  }

  Future<void> _notForMe() async {
    await ref.read(dismissedRequestIdsProvider.notifier).dismiss(_request.id);
    if (mounted) Navigator.of(context).maybePop();
  }

  Future<void> _cancel(DonorResponse r) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Cancel your offer?'),
        content: const Text(
          'The requester will see that you are not coming, and your '
          'numbers will be hidden again.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Keep it'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Cancel offer'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await _run(
      () => ref.read(responseRepositoryProvider).cancel(r, Side.donor),
    );
  }

  Future<void> _move(DonorResponse r, ResponseStatus to) =>
      _run(() => ref.read(responseRepositoryProvider).setStatus(r, to));

  @override
  Widget build(BuildContext context) {
    final me = switch (ref.watch(sessionStatusProvider)) {
      SessionReady(:final profile) => profile,
      _ => null,
    };
    if (me == null || !me.role.includesDonor) return const SizedBox.shrink();
    final now = ref.watch(nowProvider);

    final children = switch (ref.watch(myResponseProvider(_request.id))) {
      AsyncData(value: null) => _beforeOffer(me, now),
      AsyncData(value: final DonorResponse r) => _afterOffer(r, now),
      AsyncError() => [
        const _Note(
          icon: Icons.cloud_off,
          text: 'Could not load your offer. Check your connection.',
        ),
      ],
      _ => [const Center(child: CircularProgressIndicator())],
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ...children,
        if (_problem case final problem?) ...[
          const SizedBox(height: 8),
          Text(
            problem,
            style: TextStyle(color: Theme.of(context).colorScheme.error),
            textAlign: TextAlign.center,
          ),
        ],
      ],
    );
  }

  List<Widget> _beforeOffer(UserProfile me, DateTime now) {
    if (!_request.isLiveAt(now)) return const [];
    if (_blocker(me, now) case final reason?) {
      return [_Note(icon: Icons.info_outline, text: reason)];
    }
    return [
      FilledButton.icon(
        onPressed: _busy ? null : () => _offer(me),
        icon: const Icon(Icons.volunteer_activism),
        label: const Text('I can help'),
      ),
      const SizedBox(height: 8),
      const Text(DonorResponsePanel.consentNote, textAlign: TextAlign.center),
      const SizedBox(height: 8),
      TextButton(
        onPressed: _busy ? null : _notForMe,
        child: const Text('Not for me'),
      ),
    ];
  }

  List<Widget> _afterOffer(DonorResponse r, DateTime now) {
    final live = _request.isLiveAt(now);
    switch (r.status) {
      case ResponseStatus.offered:
        return [
          const _Note(
            icon: Icons.hourglass_top,
            text: 'Waiting for confirmation',
            detail: 'Your number stays hidden until the requester confirms.',
          ),
          OutlinedButton(
            onPressed: _busy ? null : () => _cancel(r),
            child: const Text('Cancel my offer'),
          ),
        ];
      case ResponseStatus.declined:
        return const [
          _Note(
            icon: Icons.do_not_disturb_on_outlined,
            text: 'The requester chose another donor',
            detail: 'Thank you for offering.',
          ),
        ];
      case ResponseStatus.cancelled:
        return [
          _Note(
            icon: Icons.cancel_outlined,
            text: r.cancelledBy == Side.requester
                ? 'The requester cancelled'
                : 'You cancelled your offer',
          ),
        ];
      case ResponseStatus.donated:
        return const [
          _Note(
            icon: Icons.favorite,
            text: 'Donation done. Thank you!',
            detail: 'It counts on your Impact tab.',
          ),
        ];
      case ResponseStatus.confirmed ||
          ResponseStatus.enRoute ||
          ResponseStatus.arrived:
        if (!live) {
          return const [
            _Note(
              icon: Icons.event_busy,
              text: 'This request was closed',
              detail: 'No need to travel. Thank you for offering.',
            ),
          ];
        }
        final contact = ref
            .watch(
              contactProvider((
                requestId: r.requestId,
                donorUid: r.donorUid,
                ofUid: _request.requesterUid,
              )),
            )
            .value;
        return [
          _Note(
            icon: r.status == ResponseStatus.arrived
                ? Icons.where_to_vote
                : Icons.check_circle_outline,
            text: r.status.label,
            detail: switch (r.status) {
              ResponseStatus.confirmed =>
                'The requester confirmed you. Tap "On my way" when you leave.',
              ResponseStatus.enRoute =>
                'They see roughly how far you are, never your exact location.',
              _ => 'Tell the blood bank staff who you are donating for.',
            },
          ),
          if (contact != null)
            ContactActions(contact: contact, role: 'Requester'),
          const SizedBox(height: 8),
          if (r.status == ResponseStatus.confirmed)
            FilledButton.icon(
              onPressed: _busy ? null : () => _move(r, ResponseStatus.enRoute),
              icon: const Icon(Icons.directions_car),
              label: const Text('On my way'),
            ),
          if (r.status != ResponseStatus.arrived) ...[
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: _busy ? null : () => _move(r, ResponseStatus.arrived),
              icon: const Icon(Icons.where_to_vote),
              label: const Text("I'm here"),
            ),
          ],
          const SizedBox(height: 8),
          TextButton(
            onPressed: _busy ? null : () => _cancel(r),
            child: const Text('Cancel my offer'),
          ),
        ];
    }
  }
}

/// The first word of a display name, at most 30 characters (rules v4).
String _firstName(String displayName) {
  final first = displayName.trim().split(RegExp(r'\s+')).first;
  return first.length <= 30 ? first : first.substring(0, 30);
}

class _Note extends StatelessWidget {
  const _Note({required this.icon, required this.text, this.detail});

  final IconData icon;
  final String text;
  final String? detail;

  @override
  Widget build(BuildContext context) => Card(
    child: ListTile(
      leading: Icon(icon),
      title: Text(text),
      subtitle: detail == null ? null : Text(detail!),
    ),
  );
}
