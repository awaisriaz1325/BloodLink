import 'dart:convert';

import 'package:bloodlink/features/hospitals/domain/hospital.dart';
import 'package:flutter/services.dart';

/// Loads the curated list bundled in `assets/data/hospitals.json`, the
/// fallback that works offline and on first launch.
class AssetHospitalRepository {
  const AssetHospitalRepository();

  static const String assetPath = 'assets/data/hospitals.json';

  Future<HospitalCatalog> load() async =>
      parse(await rootBundle.loadString(assetPath));

  /// Parses the asset's JSON text.
  static HospitalCatalog parse(String source) {
    final json = jsonDecode(source) as Map<String, dynamic>;
    return HospitalCatalog(
      attribution: json['attribution'] as String,
      hospitals: [
        for (final h in json['hospitals'] as List<dynamic>)
          Hospital.fromJson(h as Map<String, dynamic>),
      ],
    );
  }
}
