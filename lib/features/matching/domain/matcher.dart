import 'package:bloodlink/core/config/medical_config.dart';
import 'package:bloodlink/core/geo/geo_coord.dart';
import 'package:bloodlink/features/matching/domain/distance_band.dart';
import 'package:bloodlink/features/matching/domain/eligibility.dart';
import 'package:bloodlink/features/profile/domain/user_profile.dart';
import 'package:bloodlink/features/requests/domain/blood_request.dart';

/// Why "For me" can't show matches yet. Checked in this order.
enum MatchBlocker {
  notDonor,
  noBloodGroup,
  unavailable,
  notEligible,
  noLocation,
}

/// A request this donor could help with. The distance stays on this phone;
/// only [band] is shown.
class Match {
  const Match({required this.request, required this.distanceKm});

  final BloodRequest request;
  final double distanceKm;

  DistanceBand get band => DistanceBand.fromKm(distanceKm);
}

MatchBlocker? matchBlocker(
  UserProfile me, {
  required GeoCoord? at,
  required DateTime now,
}) {
  if (!me.role.includesDonor) return MatchBlocker.notDonor;
  if (me.bloodGroup == null) return MatchBlocker.noBloodGroup;
  if (!me.available) return MatchBlocker.unavailable;
  if (!isEligibleOn(me.lastDonationAt, now)) return MatchBlocker.notEligible;
  if (at == null) return MatchBlocker.noLocation;
  return null;
}

/// Live, compatible requests within [radiusKm] of [at], most urgent first,
/// then nearest, then soonest deadline. Callers check [matchBlocker] first.
List<Match> findMatches({
  required UserProfile me,
  required GeoCoord at,
  required Iterable<BloodRequest> requests,
  required double radiusKm,
  required DateTime now,
}) {
  final group = me.bloodGroup;
  if (group == null) return const [];
  final matches = <Match>[];
  for (final r in requests) {
    final where = r.location;
    if (where == null ||
        r.requesterUid == me.uid ||
        !r.isLiveAt(now) ||
        r.flagged ||
        !MedicalConfig.canGiveRedCells(group, r.bloodGroup)) {
      continue;
    }
    final km = at.distanceKmTo(where);
    if (km <= radiusKm) matches.add(Match(request: r, distanceKm: km));
  }
  return matches..sort((a, b) {
    final byUrgency = a.request.urgency.index.compareTo(
      b.request.urgency.index,
    );
    if (byUrgency != 0) return byUrgency;
    final byDistance = a.distanceKm.compareTo(b.distanceKm);
    if (byDistance != 0) return byDistance;
    return a.request.expiresAt.compareTo(b.request.expiresAt);
  });
}
