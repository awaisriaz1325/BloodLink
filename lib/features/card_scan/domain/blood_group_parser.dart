import 'package:bloodlink/features/profile/domain/blood_group.dart';

/// A group letter (OCR often reads O as 0), an optional "Rh", then a sign
/// in any common spelling: +, -, +ve, Pos, Positive, Neg, Negative. Not
/// part of a longer word or number ("B-12", "Grade" stays out).
final _group = RegExp(
  r'(?<![A-Z0-9])(AB|A|B|O|0)\s*(?:RH\s*)?'
  r'(POSITIVE|NEGATIVE|POS|NEG|\+(?:\s*VE)?|-(?:\s*VE)?)'
  r'(?![A-Z0-9])',
);

final _label = RegExp(r'BLOOD|GROUP|\bB\.?\s?G\b');

/// The blood group printed on a donor card or slip, or null when there is
/// none or it is not clear which one is meant. The user always confirms.
BloodGroup? parseBloodGroup(String text) {
  final lines = text.toUpperCase().replaceAll(RegExp('[−–—]'), '-').split('\n');
  final labelled = <BloodGroup>{};
  final all = <BloodGroup>{};
  var previousWasLabel = false;
  for (final line in lines) {
    final isLabel = _label.hasMatch(line);
    for (final m in _group.allMatches(line)) {
      final letters = m[1] == '0' ? 'O' : m[1]!;
      final positive = m[2]!.startsWith('+') || m[2]!.startsWith('POS');
      final group = BloodGroup.fromLabel('$letters${positive ? '+' : '-'}');
      if (group == null) continue;
      all.add(group);
      if (isLabel || previousWasLabel) labelled.add(group);
    }
    // "Blood group" on its own line labels the next line.
    previousWasLabel = isLabel && !_group.hasMatch(line);
  }
  if (labelled.isNotEmpty) return labelled.length == 1 ? labelled.single : null;
  return all.length == 1 ? all.single : null;
}
