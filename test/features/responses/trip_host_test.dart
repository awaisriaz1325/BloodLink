import 'dart:async';

import 'package:bloodlink/core/geo/geo_coord.dart';
import 'package:bloodlink/core/time/clock.dart';
import 'package:bloodlink/core/storage/local_settings.dart';
import 'package:bloodlink/features/auth/data/firebase_auth_repository.dart';
import 'package:bloodlink/features/auth/domain/app_user.dart';
import 'package:bloodlink/features/impact/domain/donation_log.dart';
import 'package:bloodlink/features/location/domain/location_service.dart';
import 'package:bloodlink/features/location/presentation/location_providers.dart';
import 'package:bloodlink/features/matching/domain/distance_band.dart';
import 'package:bloodlink/features/profile/domain/blood_group.dart';
import 'package:bloodlink/features/requests/data/firestore_request_repository.dart';
import 'package:bloodlink/features/requests/domain/blood_request.dart';
import 'package:bloodlink/features/responses/data/firestore_response_repository.dart';
import 'package:bloodlink/features/responses/domain/donor_response.dart';
import 'package:bloodlink/features/responses/presentation/trip_host.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/fakes.dart';

const _pims = GeoCoord(33.70227, 73.05253);
final _now = DateTime(2026, 12, 20, 12);

BloodRequest _request({Urgency urgency = Urgency.critical}) => BloodRequest(
  id: 'pims',
  requesterUid: 'req1',
  bloodGroup: BloodGroup.aPositive,
  units: 1,
  hospitalId: 'islamabad-pims',
  hospitalName: 'PIMS',
  urgency: urgency,
  status: RequestStatus.open,
  verified: false,
  createdAt: _now.subtract(const Duration(hours: 1)),
  expiresAt: _now.add(const Duration(hours: 5)),
  location: _pims,
);

DonorResponse _response(ResponseStatus status, {bool counted = false}) =>
    DonorResponse(
      requestId: 'pims',
      donorUid: 'me',
      donorName: 'Sara',
      bloodGroup: BloodGroup.oNegative,
      offerBand: DistanceBand.from5to10,
      status: status,
      counted: counted,
      updatedAt: _now,
    );

/// [km] due north of PIMS.
GeoCoord _north(double km) => GeoCoord(_pims.lat + km / 111.195, _pims.lng);

class _Rig {
  _Rig(ResponseStatus status, {bool counted = false}) {
    responses.put(_response(status, counted: counted));
  }

  final responses = FakeResponseRepository();
  final requests = FakeRequestRepository([_request()]);
  final location = FakeLocationService(access: LocationAccess.granted);
  final log = FakeDonationLogStore();
  final settings = FakeLocalSettings(onboardingSeen: true)
    ..offeredRequestIds.add('pims');
  DateTime now = DateTime(2026, 12, 20, 12);

  ProviderContainer start() {
    final c = ProviderContainer.test(
      overrides: [
        authRepositoryProvider.overrideWithValue(
          FakeAuthRepository(
            signedIn: const AppUser(uid: 'me', email: 'me@example.com'),
          ),
        ),
        responseRepositoryProvider.overrideWithValue(responses),
        requestRepositoryProvider.overrideWithValue(requests),
        locationServiceProvider.overrideWithValue(location),
        localSettingsProvider.overrideWithValue(settings),
        clockProvider.overrideWithValue(() => now),
        donationLogStoreProvider.overrideWithValue(log),
      ],
    );
    c.listen(tripHostProvider, (_, _) {});
    return c;
  }

  List<String> get writes =>
      responses.calls.where((c) => !c.startsWith('offer')).toList();
}

Future<void> _settle() => Future<void>.delayed(Duration.zero);

Future<void> _settleMany() async {
  for (var i = 0; i < 10; i++) {
    await _settle();
  }
}

void main() {
  test('reports a band and ETA, throttled, then arrives', () async {
    final rig = _Rig(ResponseStatus.enRoute);
    rig.start();
    await _settleMany();
    expect(rig.location.lastPrecise, isTrue);

    rig.location.positionsController.add(_north(3));
    await _settleMany();
    expect(rig.writes, ['progress me from2to5 8']);

    rig.now = rig.now.add(const Duration(seconds: 10));
    rig.location.positionsController.add(_north(3.01));
    await _settleMany();
    expect(rig.writes, ['progress me from2to5 8']);

    rig.location.positionsController.add(_north(0.1));
    await _settleMany();
    expect(rig.writes.last, 'status me arrived');
  });

  test('no GPS: no writes, no crash', () async {
    final rig = _Rig(ResponseStatus.enRoute);
    rig.start();
    await _settleMany();
    rig.location.positionsController.addError(Exception('GPS off'));
    await _settleMany();
    expect(rig.writes, isEmpty);
  });

  test('stops once the request is closed', () async {
    final rig = _Rig(ResponseStatus.enRoute);
    rig.start();
    await _settleMany();
    await rig.requests.close(_request(), RequestStatus.fulfilled);
    await _settleMany();
    rig.location.positionsController.add(_north(3));
    await _settleMany();
    expect(rig.writes, isEmpty);
  });

  test('counts a confirmed donation exactly once', () async {
    final rig = _Rig(ResponseStatus.donated);
    final slowWrite = Completer<void>();
    rig.responses.countGate = slowWrite.future;
    rig.start();
    await _settleMany();
    // The stream emits again before the first write comes back.
    rig.responses.put(_response(ResponseStatus.donated));
    await _settleMany();
    slowWrite.complete();
    await _settleMany();
    expect(rig.writes, ['count me pims critical=true']);
    final entry = (await rig.log.all()).single;
    expect(entry.requestId, 'pims');
    expect(entry.hospital, 'PIMS');
    expect(entry.critical, isTrue);
    expect(entry.donatedAt, rig.now);
  });

  test('after a restart a counted donation is left alone', () async {
    final rig = _Rig(ResponseStatus.donated, counted: true);
    rig.start();
    await _settleMany();
    expect(rig.writes, isEmpty);
  });
}
