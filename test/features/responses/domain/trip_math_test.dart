import 'package:bloodlink/features/matching/domain/distance_band.dart';
import 'package:bloodlink/features/responses/domain/trip_math.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('ETA at city speed, rounded up', () {
    expect(etaMinutes(0), 0);
    expect(etaMinutes(0.1), 1);
    expect(etaMinutes(5), 12);
    expect(etaMinutes(10.1), 25);
  });

  test('arrival within 150 m', () {
    expect(hasArrived(0.149), isTrue);
    expect(hasArrived(0.150), isTrue);
    expect(hasArrived(0.151), isFalse);
  });

  group('ProgressThrottle', () {
    final t0 = DateTime(2026, 12, 20, 12);

    test('first write always goes', () {
      final t = ProgressThrottle();
      expect(
        t.shouldWrite(band: DistanceBand.from2to5, eta: 8, now: t0),
        isTrue,
      );
    });

    test('nothing changed: no write', () {
      final t = ProgressThrottle()
        ..recordWrite(band: DistanceBand.from2to5, eta: 8, now: t0);
      expect(
        t.shouldWrite(
          band: DistanceBand.from2to5,
          eta: 8,
          now: t0.add(const Duration(seconds: 40)),
        ),
        isFalse,
      );
    });

    test('a change waits for the interval', () {
      final t = ProgressThrottle()
        ..recordWrite(band: DistanceBand.from2to5, eta: 8, now: t0);
      expect(
        t.shouldWrite(
          band: DistanceBand.under2,
          eta: 4,
          now: t0.add(const Duration(seconds: 10)),
        ),
        isFalse,
      );
      expect(
        t.shouldWrite(
          band: DistanceBand.under2,
          eta: 4,
          now: t0.add(const Duration(seconds: 31)),
        ),
        isTrue,
      );
    });
  });
}
