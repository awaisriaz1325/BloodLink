import 'package:bloodlink/core/geo/geo_coord.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const pims = GeoCoord(33.70227, 73.05253);
  const holyFamily = GeoCoord(33.64072, 73.05698);

  test('distance between two catalog hospitals', () {
    expect(pims.distanceKmTo(holyFamily), closeTo(6.86, 0.05));
    expect(holyFamily.distanceKmTo(pims), closeTo(6.86, 0.05));
  });

  test('distance to itself is zero', () {
    expect(pims.distanceKmTo(pims), 0);
  });

  test('value equality', () {
    expect(const GeoCoord(1, 2), const GeoCoord(1, 2));
    expect(const GeoCoord(1, 2).hashCode, const GeoCoord(1, 2).hashCode);
    expect(const GeoCoord(1, 2), isNot(const GeoCoord(2, 1)));
  });
}
