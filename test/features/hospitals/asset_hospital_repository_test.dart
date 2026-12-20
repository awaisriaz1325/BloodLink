import 'package:bloodlink/features/hospitals/data/asset_hospital_repository.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('loads the curated twin-city list with attribution', () async {
    final catalog = await const AssetHospitalRepository().load();

    expect(catalog.hospitals, hasLength(21));
    expect(catalog.attribution, '© OpenStreetMap contributors');
    expect(catalog.hospitals.map((h) => h.id).toSet(), hasLength(21));
    expect(catalog.hospitals.map((h) => h.city).toSet(), {
      'Rawalpindi',
      'Islamabad',
    });
    for (final h in catalog.hospitals) {
      expect(h.lat, inInclusiveRange(33.40, 33.85), reason: h.name);
      expect(h.lng, inInclusiveRange(72.75, 73.40), reason: h.name);
    }
  });

  test('finds a hospital by id', () async {
    final catalog = await const AssetHospitalRepository().load();
    expect(
      catalog.byId('rawalpindi-holy-family-hospital')?.name,
      'Holy Family Hospital',
    );
    expect(catalog.byId('nope'), isNull);
  });
}
