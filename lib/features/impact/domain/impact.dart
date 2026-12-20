import 'package:bloodlink/core/config/medical_config.dart';
import 'package:bloodlink/features/profile/domain/user_profile.dart';

/// Badges a donor can earn. [threshold] is a donation count; the critical
/// responder badge depends on donations to critical requests instead.
enum ImpactBadge {
  firstDonation('First donation', 1),
  regular('Regular', 3),
  hero('Hero', 5),
  champion('Champion', 10),
  criticalResponder('Critical responder', 0);

  const ImpactBadge(this.title, this.threshold);

  final String title;
  final int threshold;
}

class Impact {
  const Impact({
    required this.donations,
    required this.earned,
    required this.locked,
  });

  factory Impact.of(UserProfile profile) {
    bool has(ImpactBadge b) => b == ImpactBadge.criticalResponder
        ? profile.criticalCount >= 1
        : profile.donationCount >= b.threshold;
    return Impact(
      donations: profile.donationCount,
      earned: [
        for (final b in ImpactBadge.values)
          if (has(b)) b,
      ],
      locked: [
        for (final b in ImpactBadge.values)
          if (!has(b)) b,
      ],
    );
  }

  final int donations;
  final List<ImpactBadge> earned;
  final List<ImpactBadge> locked;

  /// Shown as "up to"; see [MedicalConfig.livesPerDonation].
  int get livesUpTo => donations * MedicalConfig.livesPerDonation;
}
