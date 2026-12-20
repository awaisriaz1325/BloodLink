import 'package:bloodlink/features/matching/domain/eligibility.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final now = DateTime(2026, 12, 20, 12);

  test('never donated: eligible now', () {
    expect(nextEligibleDate(null), isNull);
    expect(isEligibleOn(null, now), isTrue);
    expect(daysUntilEligible(null, now), 0);
  });

  test('83 days ago: one day to go', () {
    final last = now.subtract(const Duration(days: 83));
    expect(isEligibleOn(last, now), isFalse);
    expect(daysUntilEligible(last, now), 1);
  });

  test('84 days ago: eligible', () {
    final last = now.subtract(const Duration(days: 84));
    expect(isEligibleOn(last, now), isTrue);
    expect(daysUntilEligible(last, now), 0);
  });

  test('30 days ago: 54 days to go, on the right date', () {
    final last = now.subtract(const Duration(days: 30));
    expect(daysUntilEligible(last, now), 54);
    expect(nextEligibleDate(last), DateTime(2027, 2, 12));
  });

  test('a donation date in the future is never negative', () {
    final last = now.add(const Duration(days: 10));
    expect(isEligibleOn(last, now), isFalse);
    expect(daysUntilEligible(last, now), 94);
  });
}
