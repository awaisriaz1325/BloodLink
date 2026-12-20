import 'package:bloodlink/core/geo/geo_coord.dart';
import 'package:bloodlink/features/profile/domain/blood_group.dart';

enum Urgency {
  critical('Critical', Duration(hours: 6)),
  high('High', Duration(hours: 24)),
  normal('Normal', Duration(hours: 72));

  const Urgency(this.label, this.defaultDeadline);

  final String label;

  /// Suggested time until the request expires.
  final Duration defaultDeadline;

  static Urgency? fromName(String? name) {
    for (final u in values) {
      if (u.name == name) return u;
    }
    return null;
  }
}

enum RequestStatus {
  open('Open'),
  fulfilled('Fulfilled'),
  cancelled('Cancelled'),
  expired('Expired');

  const RequestStatus(this.label);
  final String label;

  static RequestStatus? fromName(String? name) {
    for (final s in values) {
      if (s.name == name) return s;
    }
    return null;
  }
}

/// A public blood request. Deliberately holds no contact details and no
/// free text.
class BloodRequest {
  const BloodRequest({
    required this.id,
    required this.requesterUid,
    required this.bloodGroup,
    required this.units,
    required this.hospitalId,
    required this.hospitalName,
    required this.urgency,
    required this.status,
    required this.verified,
    required this.createdAt,
    required this.expiresAt,
    this.flagged = false,
    this.location,
  });

  final String id;
  final String requesterUid;
  final BloodGroup bloodGroup;
  final int units;
  final String hospitalId;
  final String hospitalName;
  final Urgency urgency;
  final RequestStatus status;

  /// Set only by an admin.
  final bool verified;

  /// Hidden by an admin pending review: out of the feed and matching.
  final bool flagged;
  final DateTime createdAt;
  final DateTime expiresAt;

  /// The hospital's public location; null on requests from before Phase 3.
  final GeoCoord? location;

  String get heroTag => 'request-badge-$id';

  BloodRequest copyWith({
    RequestStatus? status,
    bool? verified,
    bool? flagged,
  }) => BloodRequest(
    id: id,
    requesterUid: requesterUid,
    bloodGroup: bloodGroup,
    units: units,
    hospitalId: hospitalId,
    hospitalName: hospitalName,
    urgency: urgency,
    status: status ?? this.status,
    verified: verified ?? this.verified,
    flagged: flagged ?? this.flagged,
    createdAt: createdAt,
    expiresAt: expiresAt,
    location: location,
  );

  bool isLiveAt(DateTime now) =>
      status == RequestStatus.open && now.isBefore(expiresAt);

  /// Open, past its deadline, but not yet closed by its owner.
  bool isLapsedAt(DateTime now) =>
      status == RequestStatus.open && !now.isBefore(expiresAt);

  String timeLeftLabel(DateTime now) {
    final left = expiresAt.difference(now);
    if (left <= Duration.zero) return 'Expired';
    if (left.inHours < 1) return '${left.inMinutes} min left';
    if (left.inDays < 1) return '${left.inHours} h left';
    return '${left.inDays} ${left.inDays == 1 ? 'day' : 'days'} left';
  }

  /// Live requests only, most urgent first, then the soonest deadline.
  static List<BloodRequest> feed(
    Iterable<BloodRequest> requests, {
    required DateTime now,
  }) => requests.where((r) => r.isLiveAt(now) && !r.flagged).toList()
    ..sort((a, b) {
      final byUrgency = a.urgency.index.compareTo(b.urgency.index);
      return byUrgency != 0 ? byUrgency : a.expiresAt.compareTo(b.expiresAt);
    });
}

/// What the form collects before a request exists.
class NewRequest {
  const NewRequest({
    required this.requesterUid,
    required this.bloodGroup,
    required this.units,
    required this.hospitalId,
    required this.hospitalName,
    required this.urgency,
    required this.expiresAt,
    required this.location,
  });

  static const int minUnits = 1;
  static const int maxUnits = 10;
  static const Duration minDeadline = Duration(hours: 1);
  static const Duration maxDeadline = Duration(days: 7);

  final String requesterUid;
  final BloodGroup bloodGroup;
  final int units;
  final String hospitalId;
  final String hospitalName;
  final Urgency urgency;
  final DateTime expiresAt;

  /// The hospital's location, from the curated catalog.
  final GeoCoord location;

  /// For the offline queue (SQLite). Times are stored in UTC.
  Map<String, Object?> toJson() => {
    'requesterUid': requesterUid,
    'bloodGroup': bloodGroup.label,
    'units': units,
    'hospitalId': hospitalId,
    'hospitalName': hospitalName,
    'urgency': urgency.name,
    'expiresAt': expiresAt.toUtc().toIso8601String(),
    'lat': location.lat,
    'lng': location.lng,
  };

  /// Throws [FormatException] on anything it doesn't recognise.
  factory NewRequest.fromJson(Map<String, Object?> json) {
    final group = BloodGroup.fromLabel(json['bloodGroup'] as String?);
    final urgency = Urgency.fromName(json['urgency'] as String?);
    final expires = DateTime.tryParse(json['expiresAt'] as String? ?? '');
    if (group == null || urgency == null || expires == null) {
      throw const FormatException('Not a saved request');
    }
    return NewRequest(
      requesterUid: json['requesterUid']! as String,
      bloodGroup: group,
      units: json['units']! as int,
      hospitalId: json['hospitalId']! as String,
      hospitalName: json['hospitalName']! as String,
      urgency: urgency,
      expiresAt: expires,
      location: GeoCoord(
        (json['lat']! as num).toDouble(),
        (json['lng']! as num).toDouble(),
      ),
    );
  }
}
