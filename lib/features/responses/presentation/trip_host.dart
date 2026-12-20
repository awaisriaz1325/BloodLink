import 'dart:async';

import 'package:bloodlink/core/geo/geo_coord.dart';
import 'package:bloodlink/core/time/clock.dart';
import 'package:bloodlink/features/impact/domain/donation_log.dart';
import 'package:bloodlink/features/location/domain/location_service.dart';
import 'package:bloodlink/features/location/presentation/location_providers.dart';
import 'package:bloodlink/features/matching/domain/distance_band.dart';
import 'package:bloodlink/features/requests/domain/blood_request.dart';
import 'package:bloodlink/features/requests/presentation/request_providers.dart';
import 'package:bloodlink/features/responses/data/firestore_response_repository.dart';
import 'package:bloodlink/features/responses/domain/donor_response.dart';
import 'package:bloodlink/features/responses/domain/trip_math.dart';
import 'package:bloodlink/features/responses/presentation/response_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Request ids already sent for counting during this app run. A slow
/// stream can emit the same uncounted response twice; this keeps it to
/// one write (the rules refuse a second count anyway).
final _countSentProvider = Provider<Set<String>>((ref) => <String>{});

/// Adds each confirmed donation to the donor's counts once, and forgets
/// offers that are over.
final _donationCounterProvider = Provider<void>((ref) {
  final repo = ref.watch(responseRepositoryProvider);
  final sent = ref.watch(_countSentProvider);
  for (final r in ref.watch(myOfferedResponsesProvider)) {
    final finished =
        r.status == ResponseStatus.declined ||
        r.status == ResponseStatus.cancelled ||
        (r.status == ResponseStatus.donated && r.counted);
    if (finished) {
      // Not during build: providers can't change others while building.
      Future.microtask(
        () => ref.read(offeredRequestIdsProvider.notifier).remove(r.requestId),
      );
      continue;
    }
    if (r.status != ResponseStatus.donated || r.counted) continue;
    final request = ref.watch(requestProvider(r.requestId)).value;
    if (request == null || !sent.add(r.requestId)) continue;
    final critical = request.urgency == Urgency.critical;
    final log = ref.read(donationLogStoreProvider);
    final now = ref.read(clockProvider);
    unawaited(
      repo
          .countDonation(r, critical: critical)
          .then((_) async {
            await log.record(
              DonationEntry(
                requestId: r.requestId,
                hospital: request.hospitalName,
                donatedAt: now(),
                critical: critical,
              ),
            );
            ref.invalidate(donationHistoryProvider);
          })
          // Let a later rebuild try again, e.g. after going offline.
          .catchError((Object _) {
            sent.remove(r.requestId);
          }),
    );
  }
});

/// En-route trips whose request is still live and located, as a stable
/// key so position tracking restarts only when that set changes.
final _liveTripKeyProvider = Provider<String>((ref) {
  final now = ref.watch(nowProvider);
  final ids = <String>[
    for (final r in ref.watch(myActiveTripsProvider))
      if (r.status == ResponseStatus.enRoute)
        if (ref.watch(requestProvider(r.requestId)).value case final req?
            when req.isLiveAt(now) && req.location != null)
          r.requestId,
  ]..sort();
  return ids.join(',');
});

/// While a trip is live: follows the phone's position, shares a distance
/// band and ETA (never coordinates), and marks arrival within 150 m.
final _tripTrackerProvider = Provider<void>((ref) {
  final key = ref.watch(_liveTripKeyProvider);
  final access = ref.watch(locationAccessProvider).value;
  if (key.isEmpty || access != LocationAccess.granted) return;

  final ids = key.split(',');
  final repo = ref.read(responseRepositoryProvider);
  final throttles = {for (final id in ids) id: ProgressThrottle()};
  final arriving = <String>{};

  void onPosition(GeoCoord here) {
    final now = ref.read(clockProvider)();
    for (final id in ids) {
      final r = ref.read(myResponseProvider(id)).value;
      final req = ref.read(requestProvider(id)).value;
      final target = req?.location;
      if (r == null || r.status != ResponseStatus.enRoute) continue;
      if (req == null || target == null || !req.isLiveAt(now)) continue;
      final km = here.distanceKmTo(target);
      if (hasArrived(km)) {
        if (arriving.add(id)) {
          unawaited(
            repo
                .setStatus(r, ResponseStatus.arrived)
                .catchError((Object _) => arriving.remove(id)),
          );
        }
        continue;
      }
      final band = DistanceBand.fromKm(km);
      final eta = etaMinutes(km);
      final throttle = throttles[id]!;
      if (!throttle.shouldWrite(band: band, eta: eta, now: now)) continue;
      throttle.recordWrite(band: band, eta: eta, now: now);
      unawaited(
        repo
            .updateProgress(r, band: band, etaMinutes: eta)
            .catchError((Object _) {}),
      );
    }
  }

  final sub = ref
      .read(locationServiceProvider)
      .positions(precise: true)
      .listen(
        onPosition,
        // No fix or GPS turned off: keep the trip, the donor can still
        // tap "I'm here".
        onError: (Object _) {},
      );
  ref.onDispose(sub.cancel);
});

/// Everything the donor's phone does in the background of a trip.
final tripHostProvider = Provider<void>((ref) {
  ref
    ..watch(_donationCounterProvider)
    ..watch(_tripTrackerProvider);
});

/// Keeps [tripHostProvider] running while the signed-in app is open.
class TripHost extends ConsumerWidget {
  const TripHost({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(tripHostProvider);
    return child;
  }
}
