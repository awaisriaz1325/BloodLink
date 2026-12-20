import 'package:bloodlink/app/session/session_providers.dart';
import 'package:bloodlink/app/session/session_status.dart';
import 'package:bloodlink/core/geo/geo_coord.dart';
import 'package:bloodlink/core/time/clock.dart';
import 'package:bloodlink/features/location/presentation/location_providers.dart';
import 'package:bloodlink/features/matching/domain/eligibility.dart';
import 'package:bloodlink/features/matching/domain/matcher.dart';
import 'package:bloodlink/features/requests/presentation/request_providers.dart';
import 'package:bloodlink/features/responses/presentation/response_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// What "For me" shows: a reason it can't, or the matches.
class MatchState {
  const MatchState({this.blocker, this.matches = const [], this.eligibleOn});

  final MatchBlocker? blocker;
  final List<Match> matches;

  /// When a donor who isn't eligible yet can give again.
  final DateTime? eligibleOn;
}

/// The radius query is centred on a rounded point (about 1 km grid) with
/// some slack, so small GPS moves don't restart the Firestore listener.
/// The matcher then measures from the exact position.
const double _gridDegrees = 0.01;
const double _querySlackKm = 2;

GeoCoord _snap(GeoCoord c) => GeoCoord(
  (c.lat / _gridDegrees).roundToDouble() * _gridDegrees,
  (c.lng / _gridDegrees).roundToDouble() * _gridDegrees,
);

final matchStateProvider = Provider<AsyncValue<MatchState>>((ref) {
  final profile = switch (ref.watch(sessionStatusProvider)) {
    SessionReady(:final profile) => profile,
    _ => null,
  };
  if (profile == null) {
    return const AsyncData(MatchState(blocker: MatchBlocker.notDonor));
  }
  final now = ref.watch(nowProvider);
  final here = ref.watch(myLocationProvider)?.coord;
  final blocker = matchBlocker(profile, at: here, now: now);
  if (blocker != null || here == null) {
    return AsyncData(
      MatchState(
        blocker: blocker ?? MatchBlocker.noLocation,
        eligibleOn: nextEligibleDate(profile.lastDonationAt),
      ),
    );
  }
  final radiusKm = ref.watch(matchRadiusKmProvider).toDouble();
  final dismissed = ref.watch(dismissedRequestIdsProvider);
  final nearby = ref.watch(
    nearbyRequestsProvider((
      center: _snap(here),
      radiusKm: radiusKm + _querySlackKm,
    )),
  );
  return nearby.whenData(
    (requests) => MatchState(
      matches: [
        for (final m in findMatches(
          me: profile,
          at: here,
          requests: requests,
          radiusKm: radiusKm,
          now: now,
        ))
          if (!dismissed.contains(m.request.id)) m,
      ],
    ),
  );
});

/// Number of current matches, for the Requests tab badge.
final matchCountProvider = Provider<int>(
  (ref) => ref.watch(matchStateProvider).value?.matches.length ?? 0,
);
