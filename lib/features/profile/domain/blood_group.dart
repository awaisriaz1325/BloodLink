/// The eight ABO/Rh blood groups, in the order shown to users.
enum BloodGroup {
  aPositive('A+'),
  aNegative('A-'),
  bPositive('B+'),
  bNegative('B-'),
  abPositive('AB+'),
  abNegative('AB-'),
  oPositive('O+'),
  oNegative('O-');

  const BloodGroup(this.label);

  /// Display and storage form, e.g. `AB+`.
  final String label;

  static BloodGroup? fromLabel(String? label) {
    for (final group in values) {
      if (group.label == label) return group;
    }
    return null;
  }
}
