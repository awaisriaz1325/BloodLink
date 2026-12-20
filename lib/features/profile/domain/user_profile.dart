import 'package:bloodlink/features/profile/domain/blood_group.dart';
import 'package:bloodlink/features/profile/domain/user_role.dart';

/// A user's public-to-themselves profile (`users/{uid}`). Contact details
/// live separately in `users/{uid}/private/contact`.
class UserProfile {
  const UserProfile({
    required this.uid,
    required this.displayName,
    required this.role,
    this.bloodGroup,
    this.available = false,
    this.lastDonationAt,
    this.donationCount = 0,
    this.criticalCount = 0,
    this.isAdmin = false,
  });

  final String uid;
  final String displayName;
  final UserRole role;

  /// Required when [role] includes donating.
  final BloodGroup? bloodGroup;
  final bool available;
  final DateTime? lastDonationAt;

  /// Confirmed donations through BloodLink.
  final int donationCount;

  /// Of those, donations to critical requests.
  final int criticalCount;

  /// Set only by the project owner in the Firebase console (`admin: true`).
  final bool isAdmin;
}
