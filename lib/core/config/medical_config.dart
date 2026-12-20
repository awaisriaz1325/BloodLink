import 'package:bloodlink/features/profile/domain/blood_group.dart';

/// Medical values and wording in one place, so they can be checked against
/// official guidance before launch.
abstract final class MedicalConfig {
  /// Shown wherever the app talks about donating.
  static const String eligibilityDisclaimer =
      'Final eligibility is decided by the blood bank.';

  /// Red-cell compatibility: recipient -> blood groups that can give to them.
  ///
  /// TODO(verify): this is the standard ABO/RhD red-cell table. Cite an
  /// official transfusion-service source before launch.
  static const Map<BloodGroup, Set<BloodGroup>> redCellDonors = {
    BloodGroup.oNegative: {BloodGroup.oNegative},
    BloodGroup.oPositive: {BloodGroup.oPositive, BloodGroup.oNegative},
    BloodGroup.aNegative: {BloodGroup.aNegative, BloodGroup.oNegative},
    BloodGroup.aPositive: {
      BloodGroup.aPositive,
      BloodGroup.aNegative,
      BloodGroup.oPositive,
      BloodGroup.oNegative,
    },
    BloodGroup.bNegative: {BloodGroup.bNegative, BloodGroup.oNegative},
    BloodGroup.bPositive: {
      BloodGroup.bPositive,
      BloodGroup.bNegative,
      BloodGroup.oPositive,
      BloodGroup.oNegative,
    },
    BloodGroup.abNegative: {
      BloodGroup.abNegative,
      BloodGroup.aNegative,
      BloodGroup.bNegative,
      BloodGroup.oNegative,
    },
    BloodGroup.abPositive: {...BloodGroup.values},
  };

  static bool canGiveRedCells(BloodGroup donor, BloodGroup recipient) =>
      redCellDonors[recipient]!.contains(donor);

  /// Minimum gap between whole-blood donations.
  ///
  /// TODO(verify): the Punjab Blood Transfusion Authority FAQ
  /// (pbta.punjab.gov.pk/faqs) states both 12 weeks and 56 days. The longer
  /// value is used until an official figure is confirmed.
  static const int minDaysBetweenWholeBloodDonations = 84;

  /// People one whole-blood donation can help; shown as "up to".
  ///
  /// TODO(verify): a common public figure, not yet from an official source.
  static const int livesPerDonation = 3;
}
