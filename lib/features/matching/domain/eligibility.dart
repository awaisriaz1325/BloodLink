import 'package:bloodlink/core/config/medical_config.dart';

DateTime _day(DateTime d) => DateTime(d.year, d.month, d.day);

/// The first day the donor may give whole blood again, or null if they have
/// never recorded a donation.
DateTime? nextEligibleDate(DateTime? lastDonationAt) {
  if (lastDonationAt == null) return null;
  final day = _day(lastDonationAt);
  return DateTime(
    day.year,
    day.month,
    day.day + MedicalConfig.minDaysBetweenWholeBloodDonations,
  );
}

bool isEligibleOn(DateTime? lastDonationAt, DateTime now) =>
    daysUntilEligible(lastDonationAt, now) == 0;

/// Whole days left until [nextEligibleDate]; 0 when eligible, never negative.
int daysUntilEligible(DateTime? lastDonationAt, DateTime now) {
  final next = nextEligibleDate(lastDonationAt);
  if (next == null) return 0;
  final today = _day(now);
  if (!today.isBefore(next)) return 0;
  // Calendar days, rounded so a daylight-saving hour never changes the count.
  return (next.difference(today).inHours / 24).round();
}
