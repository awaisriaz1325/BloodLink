import 'package:bloodlink/core/config/medical_config.dart';
import 'package:bloodlink/features/profile/domain/blood_group.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  // Recipient <- donors, copied from the Phase 3 design.
  const table = {
    'O-': ['O-'],
    'O+': ['O+', 'O-'],
    'A-': ['A-', 'O-'],
    'A+': ['A+', 'A-', 'O+', 'O-'],
    'B-': ['B-', 'O-'],
    'B+': ['B+', 'B-', 'O+', 'O-'],
    'AB-': ['AB-', 'A-', 'B-', 'O-'],
    'AB+': ['A+', 'A-', 'B+', 'B-', 'AB+', 'AB-', 'O+', 'O-'],
  };

  test('all 64 donor/recipient pairs match the table', () {
    for (final recipient in BloodGroup.values) {
      for (final donor in BloodGroup.values) {
        expect(
          MedicalConfig.canGiveRedCells(donor, recipient),
          table[recipient.label]!.contains(donor.label),
          reason: '${donor.label} -> ${recipient.label}',
        );
      }
    }
  });

  test('O- gives to everyone; AB+ only to AB+', () {
    for (final r in BloodGroup.values) {
      expect(MedicalConfig.canGiveRedCells(BloodGroup.oNegative, r), isTrue);
    }
    expect(
      [
        for (final r in BloodGroup.values)
          if (MedicalConfig.canGiveRedCells(BloodGroup.abPositive, r)) r,
      ],
      [BloodGroup.abPositive],
    );
  });
}
