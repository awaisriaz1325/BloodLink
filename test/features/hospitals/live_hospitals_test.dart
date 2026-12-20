import 'dart:convert';
import 'dart:io';

import 'package:bloodlink/core/storage/app_database.dart';
import 'package:bloodlink/features/hospitals/data/asset_hospital_repository.dart';
import 'package:bloodlink/features/hospitals/data/overpass_hospital_api.dart';
import 'package:bloodlink/features/hospitals/data/sqlite_hospital_cache.dart';
import 'package:bloodlink/features/hospitals/domain/hospital.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

const _sample = {
  'elements': [
    {
      'type': 'node',
      'id': 111,
      'lat': 33.70,
      'lon': 73.05,
      'tags': {
        'amenity': 'hospital',
        'name': 'نیا ہسپتال',
        'name:en': 'New Hospital',
      },
    },
    {
      'type': 'way',
      'id': 222,
      'center': {'lat': 33.60, 'lon': 73.06},
      'tags': {
        'amenity': 'hospital',
        'name': 'Way Hospital',
        'addr:city': 'Rawalpindi',
      },
    },
    {
      'type': 'node',
      'id': 333,
      'lat': 33.61,
      'lon': 73.07,
      'tags': {'amenity': 'hospital'},
    },
    {
      'type': 'way',
      'id': 444,
      'tags': {'name': 'No position'},
    },
  ],
};

void main() {
  group('OverpassHospitalApi', () {
    test('posts the area query with a User-Agent and parses places', () async {
      late http.Request sent;
      final api = OverpassHospitalApi(
        MockClient((request) async {
          sent = request;
          return http.Response.bytes(utf8.encode(jsonEncode(_sample)), 200);
        }),
      );
      final hospitals = await api.fetch();

      expect(sent.method, 'POST');
      expect(sent.url.toString(), OverpassHospitalApi.endpoint);
      expect(sent.headers['User-Agent'], contains('BloodLink'));
      expect(sent.bodyFields['data'], contains('"amenity"="hospital"'));
      expect(sent.bodyFields['data'], contains('33.45,72.85,33.8,73.25'));

      expect(hospitals.map((h) => h.id), ['osm-node-111', 'osm-way-222']);
      expect(hospitals.first.name, 'New Hospital');
      expect(hospitals.first.osm, 'node/111');
      expect(hospitals.last.lat, 33.60);
      expect(hospitals.last.city, 'Rawalpindi');
    });

    test('a server error or bad body is a HospitalApiException', () async {
      final busy = OverpassHospitalApi(
        MockClient((_) async => http.Response('busy', 429)),
      );
      await expectLater(busy.fetch(), throwsA(isA<HospitalApiException>()));
      final junk = OverpassHospitalApi(
        MockClient((_) async => http.Response('<html>', 200)),
      );
      await expectLater(junk.fetch(), throwsA(isA<HospitalApiException>()));
    });
  });

  group('HospitalCatalog.withLive', () {
    final bundled = AssetHospitalRepository.parse(
      File(AssetHospitalRepository.assetPath).readAsStringSync(),
    );

    test('keeps the bundled list and adds only new places', () {
      final dup = bundled.hospitals.first;
      final merged = bundled.withLive([
        Hospital(
          id: 'osm-${dup.osm!.replaceAll('/', '-')}',
          name: dup.name,
          city: '',
          lat: dup.lat,
          lng: dup.lng,
          osm: dup.osm,
        ),
        const Hospital(
          id: 'osm-node-1',
          name: 'Brand New Clinic Hospital',
          city: '',
          lat: 33.6405,
          lng: 73.0571,
          osm: 'node/1',
        ),
      ]);
      expect(merged.hospitals.length, bundled.hospitals.length + 1);
      expect(merged.byId('osm-node-1'), isNotNull);
      expect(merged.byId(dup.id), isNotNull);
    });

    test('a place without a city takes its nearest bundled neighbour\'s', () {
      final merged = bundled.withLive([
        // Right next to Holy Family Hospital, Rawalpindi.
        const Hospital(
          id: 'osm-node-2',
          name: 'Next Door Hospital',
          city: '',
          lat: 33.6408,
          lng: 73.0571,
          osm: 'node/2',
        ),
      ]);
      expect(merged.byId('osm-node-2')!.city, 'Rawalpindi');
    });

    test('a same-named place already in the list is not added twice', () {
      final first = bundled.hospitals.first;
      final merged = bundled.withLive([
        Hospital(
          id: 'osm-node-3',
          name: first.name.toUpperCase(),
          city: '',
          lat: first.lat,
          lng: first.lng,
          osm: 'node/3',
        ),
      ]);
      expect(merged.hospitals.length, bundled.hospitals.length);
    });
  });

  group('SqliteHospitalCache', () {
    sqfliteFfiInit();

    test('stores and reads back the list with its time', () async {
      final db = await AppDatabase.open(
        factory: databaseFactoryFfi,
        path: inMemoryDatabasePath,
      );
      final cache = SqliteHospitalCache(db);
      expect(await cache.read(), isNull);

      final at = DateTime.utc(2026, 12, 20, 9);
      await cache.write(const [
        Hospital(
          id: 'osm-node-9',
          name: 'Nine',
          city: 'Islamabad',
          lat: 33.7,
          lng: 73.0,
          osm: 'node/9',
        ),
      ], at);
      final read = (await cache.read())!;
      expect(read.fetchedAt, at);
      expect(read.hospitals.single.name, 'Nine');
      expect(read.hospitals.single.osm, 'node/9');
      await db.close();
    });

    test('a version 1 database upgrades and keeps its data', () async {
      final dir = await Directory.systemTemp.createTemp('bloodlink-db');
      final path = '${dir.path}/v1.db';
      final v1 = await databaseFactoryFfi.openDatabase(
        path,
        options: OpenDatabaseOptions(
          version: 1,
          onCreate: (db, _) async {
            await db.execute(
              'CREATE TABLE pending_requests (id INTEGER PRIMARY KEY '
              'AUTOINCREMENT, payload TEXT NOT NULL, created_at INTEGER NOT NULL)',
            );
            await db.execute(
              'CREATE TABLE donations (request_id TEXT PRIMARY KEY, hospital '
              'TEXT NOT NULL, donated_at INTEGER NOT NULL, critical INTEGER NOT NULL)',
            );
            await db.insert('donations', {
              'request_id': 'r1',
              'hospital': 'PIMS',
              'donated_at': 1,
              'critical': 0,
            });
          },
        ),
      );
      await v1.close();

      final db = await AppDatabase.open(
        factory: databaseFactoryFfi,
        path: path,
      );
      expect(await db.getVersion(), AppDatabase.version);
      expect((await db.query('donations')).single['hospital'], 'PIMS');
      await SqliteHospitalCache(db).write(const [], DateTime.utc(2026));
      await db.close();
      await dir.delete(recursive: true);
    });
  });
}
