import 'dart:convert';

import 'package:bloodlink/features/hospitals/domain/hospital.dart';
import 'package:http/http.dart' as http;

class HospitalApiException implements Exception {
  const HospitalApiException(this.message);
  final String message;

  @override
  String toString() => 'HospitalApiException: $message';
}

/// Hospitals in Rawalpindi and Islamabad from OpenStreetMap, through the
/// free public Overpass API. Its usage policy asks for light use (well
/// under 10,000 queries a day) and an identifying User-Agent; the data is
/// ODbL, credited wherever it is shown. The app calls this only when the
/// user refreshes or the cache is over 30 days old.
class OverpassHospitalApi {
  OverpassHospitalApi(this._client);

  final http.Client _client;

  static const String endpoint = 'https://overpass-api.de/api/interpreter';

  /// south, west, north, east: the twin cities and their edges.
  static const (double, double, double, double) area = (
    33.45,
    72.85,
    33.80,
    73.25,
  );

  static String get query {
    final (s, w, n, e) = area;
    return '[out:json][timeout:25];'
        'nwr["amenity"="hospital"]["name"]($s,$w,$n,$e);'
        'out center tags;';
  }

  Future<List<Hospital>> fetch() async {
    final http.Response res;
    try {
      res = await _client
          .post(
            Uri.parse(endpoint),
            headers: {'User-Agent': 'BloodLink/0.7 (student project app)'},
            body: {'data': query},
          )
          .timeout(const Duration(seconds: 40));
    } on Exception catch (e) {
      throw HospitalApiException('network: $e');
    }
    if (res.statusCode != 200) {
      throw HospitalApiException('HTTP ${res.statusCode}');
    }
    try {
      final json =
          jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
      return [
        for (final e in json['elements'] as List<dynamic>)
          ?_parse(e as Map<String, dynamic>),
      ];
    } on Object catch (e) {
      throw HospitalApiException('bad response: $e');
    }
  }

  static Hospital? _parse(Map<String, dynamic> e) {
    final tags = (e['tags'] as Map?)?.cast<String, dynamic>() ?? const {};
    final name = (tags['name:en'] ?? tags['name']) as String?;
    final type = e['type'] as String?;
    final id = e['id'];
    final center = (e['center'] as Map?)?.cast<String, dynamic>() ?? e;
    final lat = center['lat'];
    final lng = center['lon'];
    if (name == null ||
        name.trim().isEmpty ||
        type == null ||
        id is! int ||
        lat is! num ||
        lng is! num) {
      return null;
    }
    final city = tags['addr:city'] as String?;
    return Hospital(
      id: 'osm-$type-$id',
      name: name.trim(),
      city: city == 'Islamabad' || city == 'Rawalpindi' ? city! : '',
      lat: lat.toDouble(),
      lng: lng.toDouble(),
      osm: '$type/$id',
    );
  }
}
