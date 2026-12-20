import 'package:bloodlink/core/format/date_format.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('formats dates', () {
    expect(formatDate(DateTime(2026, 12, 20)), '20 Dec 2026');
  });

  test('formats date-times with 12-hour clock', () {
    expect(formatDateTime(DateTime(2026, 12, 20, 18, 5)), '20 Dec, 6:05 pm');
    expect(formatDateTime(DateTime(2026, 1, 2, 0, 30)), '2 Jan, 12:30 am');
    expect(formatDateTime(DateTime(2026, 1, 2, 12)), '2 Jan, 12:00 pm');
  });
}
