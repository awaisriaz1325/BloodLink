import 'package:bloodlink/features/card_scan/domain/blood_group_parser.dart';
import 'package:bloodlink/features/profile/domain/blood_group.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const cases = <String, BloodGroup?>{
    'Blood Group: O+': BloodGroup.oPositive,
    'BLOOD GROUP\nAB NEG': BloodGroup.abNegative,
    'Name: Sara Khan\nGroup B Positive': BloodGroup.bPositive,
    'O +ve': BloodGroup.oPositive,
    'B -ve': BloodGroup.bNegative,
    'A Rh+': BloodGroup.aPositive,
    'Blood group: AB RH NEGATIVE': BloodGroup.abNegative,
    '0+': BloodGroup.oPositive, // OCR reads O as zero
    'O−': BloodGroup.oNegative, // Unicode minus
    'A–': BloodGroup.aNegative, // en dash
    'Donor card\nA+\nDonated 12-03-2026': BloodGroup.aPositive,
    'Blood group: AB+\nCompatible with A+ and B+': BloodGroup.abPositive,
    'Vitamin B-12': null,
    'A+ and B+ are both fine': null, // two groups, no label: unsure
    'Blood group: A+\nBlood group: B+': null, // two labelled: unsure
    'Type O': null, // no sign
    '': null,
    'Pakistan Red Crescent Donor Card': null,
  };

  for (final MapEntry(key: text, value: expected) in cases.entries) {
    test('"${text.replaceAll('\n', r'\n')}" → ${expected?.label}', () {
      expect(parseBloodGroup(text), expected);
    });
  }
}
