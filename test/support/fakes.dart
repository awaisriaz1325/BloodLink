import 'dart:async';

import 'package:bloodlink/features/admin/domain/admin_repository.dart';
import 'package:bloodlink/features/admin/domain/report.dart';
import 'package:bloodlink/features/share/presentation/share_providers.dart';

import 'package:bloodlink/core/network/connectivity_service.dart';
import 'package:bloodlink/features/shake/domain/shake_service.dart';
import 'package:bloodlink/features/impact/domain/donation_log.dart';
import 'package:bloodlink/features/requests/domain/pending_request_store.dart';

import 'package:bloodlink/features/responses/domain/donor_response.dart';
import 'package:bloodlink/features/responses/domain/response_repository.dart';
import 'package:bloodlink/features/matching/domain/distance_band.dart';
import 'package:bloodlink/features/profile/domain/blood_group.dart';
import 'package:bloodlink/features/location/domain/location_service.dart';
import 'package:bloodlink/core/geo/geo_coord.dart';
import 'package:bloodlink/core/storage/local_settings.dart';
import 'package:bloodlink/features/auth/domain/app_user.dart';
import 'package:bloodlink/features/auth/domain/auth_failure.dart';
import 'package:bloodlink/features/auth/domain/auth_repository.dart';
import 'package:bloodlink/features/profile/domain/profile_repository.dart';
import 'package:bloodlink/features/profile/domain/user_profile.dart';
import 'package:bloodlink/features/requests/domain/blood_request.dart';
import 'package:bloodlink/features/requests/domain/request_repository.dart';
import 'package:material_ui/material_ui.dart';

/// In-memory [LocalSettings] for tests.
class FakeLocalSettings implements LocalSettings {
  FakeLocalSettings({
    this.onboardingSeen = false,
    this.themeMode = ThemeMode.system,
    this.areaHospitalId,
    this.matchRadiusKm = 10,
    this.shakeToRequest = false,
  });

  @override
  bool shakeToRequest;

  @override
  Future<void> setShakeToRequest(bool enabled) async =>
      shakeToRequest = enabled;

  @override
  String? areaHospitalId;

  @override
  int matchRadiusKm;

  @override
  Future<void> setAreaHospitalId(String? id) async => areaHospitalId = id;

  @override
  Future<void> setMatchRadiusKm(int km) async => matchRadiusKm = km;

  @override
  final Set<String> offeredRequestIds = {};

  @override
  Future<void> addOfferedRequest(String id) async => offeredRequestIds.add(id);

  @override
  Future<void> removeOfferedRequest(String id) async =>
      offeredRequestIds.remove(id);

  @override
  final Set<String> dismissedRequestIds = {};

  @override
  Future<void> dismissRequest(String id) async => dismissedRequestIds.add(id);

  @override
  bool onboardingSeen;

  @override
  ThemeMode themeMode;

  @override
  Future<void> markOnboardingSeen() async => onboardingSeen = true;

  @override
  Future<void> setThemeMode(ThemeMode mode) async => themeMode = mode;
}

/// Scriptable [LocationService]: set [access], push positions through
/// [positionsController], and read the call counters.
class FakeLocationService implements LocationService {
  FakeLocationService({
    this.access = LocationAccess.denied,
    this.grantOnRequest,
  });

  LocationAccess access;

  /// What [request] changes [access] to; null leaves it as it is.
  LocationAccess? grantOnRequest;
  final positionsController = StreamController<GeoCoord>.broadcast();
  int requests = 0;
  int appSettingsOpened = 0;
  int locationSettingsOpened = 0;

  /// The `precise` flag of the latest [positions] call.
  bool? lastPrecise;

  @override
  Future<LocationAccess> check() async => access;

  @override
  Future<LocationAccess> request() async {
    requests++;
    if (grantOnRequest case final next?) access = next;
    return access;
  }

  @override
  Stream<GeoCoord> positions({bool precise = false}) {
    lastPrecise = precise;
    return positionsController.stream;
  }

  @override
  Future<void> openAppSettings() async => appSettingsOpened++;

  @override
  Future<void> openLocationSettings() async => locationSettingsOpened++;
}

/// In-memory [AuthRepository]. Set [googleResult] or [failure] to steer it.
class FakeAuthRepository implements AuthRepository {
  FakeAuthRepository({AppUser? signedIn}) : _user = signedIn;

  AppUser? _user;
  final _changes = StreamController<AppUser?>.broadcast();

  /// Returned by [signInWithGoogle]; null simulates a cancelled picker.
  AppUser? googleResult;

  /// When set, sign-in methods throw it.
  AuthFailure? failure;
  final calls = <String>[];

  void _set(AppUser? user) {
    _user = user;
    _changes.add(user);
  }

  @override
  Stream<AppUser?> authStateChanges() async* {
    yield _user;
    yield* _changes.stream;
  }

  @override
  AppUser? get currentUser => _user;

  @override
  Future<void> signInWithEmail(String email, String password) async {
    calls.add('signIn:$email');
    if (failure != null) throw failure!;
    _set(AppUser(uid: 'email-user', email: email));
  }

  @override
  Future<void> signUpWithEmail(String email, String password) async {
    calls.add('signUp:$email');
    if (failure != null) throw failure!;
    _set(AppUser(uid: 'email-user', email: email));
  }

  @override
  Future<void> sendPasswordReset(String email) async =>
      calls.add('reset:$email');

  @override
  Future<AppUser?> signInWithGoogle() async {
    calls.add('google');
    if (failure != null) throw failure!;
    if (googleResult != null) _set(googleResult);
    return googleResult;
  }

  @override
  Future<void> signOut() async {
    calls.add('signOut');
    _set(null);
  }
}

/// In-memory [ProfileRepository].
class FakeProfileRepository implements ProfileRepository {
  FakeProfileRepository([Map<String, UserProfile>? profiles, this.phones])
    : profiles = {...?profiles};

  final Map<String, UserProfile> profiles;

  /// Private phone numbers by uid. Null means everyone has
  /// `+923001234567`; an empty map means nobody has one.
  final Map<String, String>? phones;
  final saved = <({UserProfile profile, String phone, String? email})>[];
  final _changes = StreamController<String>.broadcast();

  /// When set, [saveProfile] throws it.
  Exception? failure;

  @override
  Stream<UserProfile?> watchProfile(String uid) async* {
    yield profiles[uid];
    yield* _changes.stream.where((id) => id == uid).map((id) => profiles[id]);
  }

  @override
  Future<void> saveProfile(
    UserProfile profile, {
    required String phone,
    String? email,
  }) async {
    if (failure != null) throw failure!;
    saved.add((profile: profile, phone: phone, email: email));
    profiles[profile.uid] = profile;
    _changes.add(profile.uid);
  }

  @override
  Future<String?> readPhone(String uid) async =>
      phones == null ? '+923001234567' : phones![uid];

  /// Replaces a stored profile and notifies watchers.
  void put(UserProfile profile) {
    profiles[profile.uid] = profile;
    _changes.add(profile.uid);
  }

  @override
  Future<void> setAvailability(String uid, {required bool available}) async {
    final p = profiles[uid]!;
    profiles[uid] = UserProfile(
      uid: p.uid,
      displayName: p.displayName,
      role: p.role,
      bloodGroup: p.bloodGroup,
      available: available,
      lastDonationAt: p.lastDonationAt,
      donationCount: p.donationCount,
      criticalCount: p.criticalCount,
      isAdmin: p.isAdmin,
    );
    _changes.add(uid);
  }
}

/// In-memory [RequestRepository] that mirrors the one-open-request lock.
class FakeRequestRepository implements RequestRepository {
  FakeRequestRepository([Iterable<BloodRequest> initial = const []]) {
    for (final r in initial) {
      requests[r.id] = r;
      if (r.status == RequestStatus.open) locks[r.requesterUid] = r.id;
    }
  }

  final requests = <String, BloodRequest>{};
  final locks = <String, String>{};

  /// When set, the open-requests stream fails with it.
  Object? feedError;
  final _changes = StreamController<void>.broadcast();
  int _next = 0;

  Stream<T> _watch<T>(T Function() read) async* {
    yield read();
    yield* _changes.stream.map((_) => read());
  }

  @override
  Stream<List<BloodRequest>> watchOpenRequests() => feedError != null
      ? Stream.error(feedError!)
      : _watch(
          () => requests.values
              .where((r) => r.status == RequestStatus.open)
              .toList(),
        );

  @override
  Stream<BloodRequest?> watchRequest(String id) => _watch(() => requests[id]);

  @override
  Stream<List<BloodRequest>> watchNearby(GeoCoord center, double radiusKm) =>
      _watch(
        () => [
          for (final r in requests.values)
            if (r.location case final at?
                when center.distanceKmTo(at) <= radiusKm)
              r,
        ],
      );

  @override
  Stream<String?> watchMyOpenRequestId(String uid) => _watch(() => locks[uid]);

  /// When set, [create] throws it (e.g. a network failure).
  Object? createError;

  @override
  Future<String> create(NewRequest r) async {
    if (createError case final e?) throw e;
    if (locks.containsKey(r.requesterUid)) {
      throw StateError('lock exists: rules would refuse this');
    }
    final id = 'req-${_next++}';
    requests[id] = BloodRequest(
      id: id,
      requesterUid: r.requesterUid,
      bloodGroup: r.bloodGroup,
      units: r.units,
      hospitalId: r.hospitalId,
      hospitalName: r.hospitalName,
      urgency: r.urgency,
      status: RequestStatus.open,
      verified: false,
      createdAt: DateTime(2026, 12, 20, 12),
      expiresAt: r.expiresAt,
      location: r.location,
    );
    locks[r.requesterUid] = id;
    _changes.add(null);
    return id;
  }

  @override
  Future<void> close(BloodRequest request, RequestStatus status) async {
    final r = requests[request.id]!;
    requests[request.id] = r.copyWith(status: status);
    locks.remove(r.requesterUid);
    _changes.add(null);
  }

  @override
  Future<void> clearStaleLock(String uid) async {
    locks.remove(uid);
    _changes.add(null);
  }
}

/// In-memory [ResponseRepository] that records calls and applies them.
class FakeResponseRepository implements ResponseRepository {
  FakeResponseRepository([Iterable<DonorResponse> initial = const []]) {
    for (final r in initial) {
      responses[(r.requestId, r.donorUid)] = r;
    }
  }

  final responses = <(String, String), DonorResponse>{};

  /// Shared cards by (requestId, donorUid, ofUid).
  final contacts = <(String, String, String), ContactCard>{};
  final calls = <String>[];
  final _changes = StreamController<void>.broadcast();

  Stream<T> _watch<T>(T Function() read) async* {
    yield read();
    yield* _changes.stream.map((_) => read());
  }

  /// Replaces a response as if the other phone changed it.
  void put(DonorResponse r) {
    responses[(r.requestId, r.donorUid)] = r;
    _changes.add(null);
  }

  DonorResponse _with(
    DonorResponse r, {
    ResponseStatus? status,
    DistanceBand? liveBand,
    int? etaMinutes,
    bool clearProgress = false,
    Side? cancelledBy,
    bool? counted,
  }) => DonorResponse(
    requestId: r.requestId,
    donorUid: r.donorUid,
    donorName: r.donorName,
    bloodGroup: r.bloodGroup,
    offerBand: r.offerBand,
    status: status ?? r.status,
    liveBand: clearProgress ? null : liveBand ?? r.liveBand,
    etaMinutes: clearProgress ? null : etaMinutes ?? r.etaMinutes,
    cancelledBy: cancelledBy ?? r.cancelledBy,
    counted: counted ?? r.counted,
    updatedAt: DateTime(2026, 12, 20, 12),
  );

  DonorResponse _current(DonorResponse r) =>
      responses[(r.requestId, r.donorUid)] ?? r;

  @override
  Stream<List<DonorResponse>> watchResponses(String requestId) => _watch(
    () => [
      for (final r in responses.values)
        if (r.requestId == requestId) r,
    ],
  );

  @override
  Stream<DonorResponse?> watchResponse(String requestId, String donorUid) =>
      _watch(() => responses[(requestId, donorUid)]);

  @override
  Stream<ContactCard?> watchContact(
    String requestId,
    String donorUid,
    String ofUid,
  ) => _watch(() {
    final r = responses[(requestId, donorUid)];
    if (r == null || !r.contactsVisible) return null;
    return contacts[(requestId, donorUid, ofUid)];
  });

  @override
  Future<void> offer({
    required BloodRequest request,
    required String donorUid,
    required String donorName,
    required BloodGroup bloodGroup,
    required DistanceBand band,
    required ContactCard myContact,
  }) async {
    calls.add('offer ${request.id} ${band.name} ${myContact.phone}');
    contacts[(request.id, donorUid, donorUid)] = myContact;
    put(
      DonorResponse(
        requestId: request.id,
        donorUid: donorUid,
        donorName: donorName,
        bloodGroup: bloodGroup,
        offerBand: band,
        status: ResponseStatus.offered,
        updatedAt: DateTime(2026, 12, 20, 12),
      ),
    );
  }

  @override
  Future<void> confirm(
    DonorResponse r, {
    required String requesterUid,
    required ContactCard myContact,
  }) async {
    calls.add('confirm ${r.donorUid} ${myContact.name} ${myContact.phone}');
    contacts[(r.requestId, r.donorUid, requesterUid)] = myContact;
    put(_with(_current(r), status: ResponseStatus.confirmed));
  }

  @override
  Future<void> decline(DonorResponse r) async {
    calls.add('decline ${r.donorUid}');
    put(_with(_current(r), status: ResponseStatus.declined));
  }

  @override
  Future<void> setStatus(DonorResponse r, ResponseStatus to) async {
    calls.add('status ${r.donorUid} ${to.wire}');
    put(
      _with(
        _current(r),
        status: to,
        clearProgress: to != ResponseStatus.enRoute,
      ),
    );
  }

  @override
  Future<void> updateProgress(
    DonorResponse r, {
    required DistanceBand band,
    required int etaMinutes,
  }) async {
    calls.add('progress ${r.donorUid} ${band.name} $etaMinutes');
    put(_with(_current(r), liveBand: band, etaMinutes: etaMinutes));
  }

  @override
  Future<void> cancel(DonorResponse r, Side by) async {
    calls.add('cancel ${r.donorUid} ${by.name}');
    put(
      _with(
        _current(r),
        status: ResponseStatus.cancelled,
        cancelledBy: by,
        clearProgress: true,
      ),
    );
  }

  /// When set, counting waits for it, like a slow network write.
  Future<void>? countGate;

  @override
  Future<void> countDonation(DonorResponse r, {required bool critical}) async {
    calls.add('count ${r.donorUid} ${r.requestId} critical=$critical');
    await countGate;
    put(_with(_current(r), counted: true));
  }
}

/// In-memory offline queue.
class FakePendingRequestStore implements PendingRequestStore {
  final _rows = <PendingRequest>[];
  var _next = 1;

  @override
  Future<List<PendingRequest>> all() async => List.of(_rows);

  @override
  Future<int> add(NewRequest request, {required DateTime at}) async {
    final id = _next++;
    _rows.add(PendingRequest(id: id, request: request, createdAt: at));
    return id;
  }

  @override
  Future<void> remove(int id) async => _rows.removeWhere((p) => p.id == id);
}

/// Scriptable network state.
class FakeConnectivityService implements ConnectivityService {
  FakeConnectivityService({this.online = true});

  bool online;
  final _changes = StreamController<bool>.broadcast();

  void setOnline(bool value) {
    online = value;
    _changes.add(value);
  }

  @override
  Future<bool> isOnline() async => online;

  @override
  Stream<bool> changes() => _changes.stream;
}

/// In-memory donation history.
class FakeDonationLogStore implements DonationLogStore {
  final _entries = <String, DonationEntry>{};

  @override
  Future<void> record(DonationEntry entry) async =>
      _entries.putIfAbsent(entry.requestId, () => entry);

  @override
  Future<List<DonationEntry>> all() async =>
      _entries.values.toList()
        ..sort((a, b) => b.donatedAt.compareTo(a.donatedAt));
}

/// Shakes on demand.
class FakeShakeService implements ShakeService {
  final _controller = StreamController<void>.broadcast();

  bool get listening => _controller.hasListener;

  void shake() => _controller.add(null);

  @override
  Stream<void> shakes() => _controller.stream;
}

/// Shares the request map of [requests], so moderation shows up everywhere.
class FakeAdminRepository implements AdminRepository {
  FakeAdminRepository(
    this.requests, [
    Iterable<RequestReport> initial = const [],
  ]) : reports = {for (final r in initial) r.id: r};

  final FakeRequestRepository requests;
  final Map<String, RequestReport> reports;
  final resolved = <String>[];
  final _reportChanges = StreamController<void>.broadcast();

  /// When set, [report] throws it (e.g. already reported).
  Object? reportError;

  @override
  Stream<List<BloodRequest>> watchRecentRequests() =>
      requests._watch(() => requests.requests.values.toList());

  @override
  Future<void> moderate(
    String requestId, {
    bool? verified,
    bool? flagged,
    RequestStatus? status,
  }) async {
    final r = requests.requests[requestId]!;
    requests.requests[requestId] = r.copyWith(
      verified: verified,
      flagged: flagged,
      status: status,
    );
    requests._changes.add(null);
  }

  @override
  Stream<List<RequestReport>> watchOpenReports() async* {
    yield reports.values.toList();
    yield* _reportChanges.stream.map((_) => reports.values.toList());
  }

  @override
  Future<void> resolveReport(String reportId) async {
    reports.remove(reportId);
    resolved.add(reportId);
    _reportChanges.add(null);
  }

  @override
  Future<void> report({
    required String requestId,
    required String reporterUid,
    required ReportReason reason,
  }) async {
    if (reportError case final e?) throw e;
    final id = RequestReport.idFor(requestId, reporterUid);
    reports[id] = RequestReport(
      id: id,
      requestId: requestId,
      reporterUid: reporterUid,
      reason: reason,
      createdAt: DateTime(2026, 12, 20, 12),
    );
    _reportChanges.add(null);
  }
}

class FakeTextSharer implements TextSharer {
  final shared = <String>[];

  @override
  Future<void> shareText(String text, {String? subject}) async =>
      shared.add(text);
}
