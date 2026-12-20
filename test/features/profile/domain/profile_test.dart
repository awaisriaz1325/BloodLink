import 'package:bloodlink/features/profile/domain/blood_group.dart';
import 'package:bloodlink/features/profile/domain/profile_validators.dart';
import 'package:bloodlink/features/profile/domain/user_role.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('BloodGroup', () {
    test('has the eight ABO/Rh groups in display order', () {
      expect(BloodGroup.values.map((g) => g.label).toList(), [
        'A+', 'A-', 'B+', 'B-', 'AB+', 'AB-', 'O+', 'O-', //
      ]);
    });

    test('fromLabel round-trips and rejects unknown labels', () {
      for (final group in BloodGroup.values) {
        expect(BloodGroup.fromLabel(group.label), group);
      }
      expect(BloodGroup.fromLabel('C+'), isNull);
      expect(BloodGroup.fromLabel(null), isNull);
    });
  });

  group('UserRole', () {
    test('only donor and both include donating', () {
      expect(UserRole.donor.includesDonor, isTrue);
      expect(UserRole.both.includesDonor, isTrue);
      expect(UserRole.requester.includesDonor, isFalse);
    });

    test('fromName rejects anything a user must not pick', () {
      expect(UserRole.fromName('donor'), UserRole.donor);
      expect(UserRole.fromName('admin'), isNull);
      expect(UserRole.fromName('staff'), isNull);
    });
  });

  group('ProfileValidators.normalisePhone', () {
    const expected = '+923001234567';
    for (final input in [
      '03001234567',
      '0300 1234567',
      '0300-1234567',
      '+92 300 1234567',
      '923001234567',
      '00923001234567',
    ]) {
      test('"$input" becomes $expected', () {
        expect(ProfileValidators.normalisePhone(input), expected);
      });
    }

    for (final input in ['12345', '0511234567', '+9230012345678', '', 'abc']) {
      test('"$input" is rejected', () {
        expect(ProfileValidators.normalisePhone(input), isNull);
        expect(ProfileValidators.phone(input), isNotNull);
      });
    }
  });

  group('ProfileValidators', () {
    test('name must be 2 to 60 characters after trimming', () {
      expect(ProfileValidators.name(' A '), isNotNull);
      expect(ProfileValidators.name('Ali'), isNull);
      expect(ProfileValidators.name('x' * 61), isNotNull);
      expect(ProfileValidators.name(null), isNotNull);
    });

    test('last donation date cannot be in the future', () {
      final now = DateTime(2026, 12, 20, 12);
      expect(ProfileValidators.lastDonation(null, now: now), isNull);
      expect(
        ProfileValidators.lastDonation(DateTime(2026, 6, 1), now: now),
        isNull,
      );
      expect(
        ProfileValidators.lastDonation(DateTime(2026, 12, 21), now: now),
        isNotNull,
      );
    });
  });

  test('a stored number shows in local form and normalises back', () {
    expect(ProfileValidators.displayPhone('+923001234567'), '0300 1234567');
    expect(
      ProfileValidators.normalisePhone(
        ProfileValidators.displayPhone('+923001234567'),
      ),
      '+923001234567',
    );
    expect(ProfileValidators.displayPhone('junk'), 'junk');
  });
}
