import 'package:bloodlink/features/matching/domain/distance_band.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('band edges', () {
    expect(DistanceBand.fromKm(0), DistanceBand.under2);
    expect(DistanceBand.fromKm(1.99), DistanceBand.under2);
    expect(DistanceBand.fromKm(2), DistanceBand.from2to5);
    expect(DistanceBand.fromKm(4.99), DistanceBand.from2to5);
    expect(DistanceBand.fromKm(5), DistanceBand.from5to10);
    expect(DistanceBand.fromKm(10), DistanceBand.from10to20);
    expect(DistanceBand.fromKm(20), DistanceBand.over20);
  });

  test('labels', () {
    expect(DistanceBand.under2.label, 'Under 2 km');
    expect(DistanceBand.from2to5.label, '2–5 km');
    expect(DistanceBand.from5to10.label, '5–10 km');
    expect(DistanceBand.from10to20.label, '10–20 km');
  });
}
