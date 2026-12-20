/// Form checks for the profile. Each returns an error message, or null
/// when the value is fine, so they plug straight into `TextFormField`.
abstract final class ProfileValidators {
  static String? name(String? value) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.length < 2) return 'Enter your name';
    if (trimmed.length > 60) return 'Keep it under 60 characters';
    return null;
  }

  static String? phone(String? value) => normalisePhone(value) == null
      ? 'Enter a Pakistani mobile number, e.g. 0300 1234567'
      : null;

  /// Returns the number as `+923XXXXXXXXX`, or null if it is not a
  /// Pakistani mobile number.
  static String? normalisePhone(String? value) {
    if (value == null) return null;
    var digits = value.replaceAll(RegExp(r'[\s\-()]'), '');
    if (digits.startsWith('+')) {
      digits = digits.substring(1);
    } else if (digits.startsWith('00')) {
      digits = digits.substring(2);
    } else if (digits.startsWith('0')) {
      digits = '92${digits.substring(1)}';
    }
    return RegExp(r'^923\d{9}$').hasMatch(digits) ? '+$digits' : null;
  }

  /// `+923001234567` back to the local form `0300 1234567`.
  static String displayPhone(String normalised) {
    if (!RegExp(r'^\+923\d{9}$').hasMatch(normalised)) return normalised;
    final local = '0${normalised.substring(3)}';
    return '${local.substring(0, 4)} ${local.substring(4)}';
  }

  static String? lastDonation(DateTime? value, {DateTime? now}) {
    if (value == null) return null;
    final today = now ?? DateTime.now();
    final endOfToday = DateTime(today.year, today.month, today.day + 1);
    if (!value.isBefore(endOfToday)) return 'Date cannot be in the future';
    return null;
  }
}
