import 'package:bloodlink/features/matching/domain/distance_band.dart';
import 'package:bloodlink/features/profile/domain/blood_group.dart';

/// Where a donor's offer stands.
enum ResponseStatus {
  offered('Waiting for confirmation'),
  confirmed('Confirmed'),
  declined('Declined'),
  enRoute('On my way'),
  arrived('Arrived'),
  donated('Donated'),
  cancelled('Cancelled');

  const ResponseStatus(this.label);

  final String label;

  /// Name stored in Firestore.
  String get wire => this == enRoute ? 'en_route' : name;

  static ResponseStatus? fromWire(String? wire) {
    for (final s in values) {
      if (s.wire == wire) return s;
    }
    return null;
  }
}

/// Which side of a match did something.
enum Side { donor, requester }

/// A phone number one side chose to share with the other.
class ContactCard {
  const ContactCard({required this.name, required this.phone});

  final String name;

  /// `+923XXXXXXXXX`.
  final String phone;

  /// wa.me links take the number without the plus.
  String get whatsAppDigits => phone.replaceAll(RegExp(r'[^0-9]'), '');
}

/// A donor's offer on one request (`requests/{rid}/responses/{donorUid}`).
/// Holds no coordinates: progress is a band and an ETA.
class DonorResponse {
  const DonorResponse({
    required this.requestId,
    required this.donorUid,
    required this.donorName,
    required this.bloodGroup,
    required this.offerBand,
    required this.status,
    required this.updatedAt,
    this.liveBand,
    this.etaMinutes,
    this.cancelledBy,
    this.counted = false,
  });

  final String requestId;
  final String donorUid;
  final String donorName;
  final BloodGroup bloodGroup;
  final DistanceBand offerBand;
  final ResponseStatus status;
  final DistanceBand? liveBand;
  final int? etaMinutes;
  final Side? cancelledBy;

  /// True once the donor's donation count went up for this response.
  final bool counted;
  final DateTime updatedAt;

  /// Confirmed and not yet finished.
  bool get isActive =>
      status == ResponseStatus.confirmed ||
      status == ResponseStatus.enRoute ||
      status == ResponseStatus.arrived;

  bool get isOpen => status == ResponseStatus.offered || isActive;

  /// Whether the two sides may see each other's numbers.
  bool get contactsVisible => isActive || status == ResponseStatus.donated;
}
