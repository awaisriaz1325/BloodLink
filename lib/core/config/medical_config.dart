/// Medical values and wording in one place, so they can be checked against
/// official guidance before launch.
///
/// TODO(verify): every value added here (compatibility table, minimum gap
/// between donations) must be checked against WHO / Pakistani blood
/// transfusion authority guidance before it is relied on.
abstract final class MedicalConfig {
  /// Shown wherever the app talks about donating.
  static const String eligibilityDisclaimer =
      'Final eligibility is decided by the blood bank.';
}
