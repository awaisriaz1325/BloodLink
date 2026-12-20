# Phase 3 — Location and matching Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Donors see compatible, nearby open requests ("For me"), each with
only a distance band. Their location never leaves the phone. The Radar tab
shows a live OpenStreetMap map.

**Architecture:**
- Requests gain a public `geo` field taken from their hospital.
- Each donor's app runs a geohash radius query (geoflutterfire_plus) around
  its own position, held in memory, or around a picked area kept on the
  device. Then a pure-Dart matcher filters by blood type, availability,
  eligibility and distance.
- Riverpod providers join location, profile, settings and requests. The
  screens only read them.

**Tech Stack:** Flutter 3.50.3, Riverpod 3, go_router 18, cloud_firestore 7,
geolocator ^14.2.0, geoflutterfire_plus ^0.2.0, flutter_map ^8.4.0,
latlong2 ^0.10.1, fake_cloud_firestore for tests, and the Firestore
emulator for rules.

**Spec:** `docs/superpowers/specs/2026-12-20-phase-3-location-matching-design.md`

## Global Constraints

- No donor location, coarse or exact, is ever written to Firestore.
- Others' distances are shown only as bands: "Under 2 km", "2–5 km",
  "5–10 km", "10–20 km".
- The radius is 5, 10 or 20 km. The default is 10.
- `minDaysBetweenWholeBloodDonations = 84`. The compatibility table is
  copied verbatim from the spec. Both are marked TODO(verify) in
  `medical_config.dart`.
- No new Firestore index and no paid services. Rules are pasted by the
  owner.
- OSM tiles: `https://tile.openstreetmap.org/{z}/{x}/{y}.png`,
  `userAgentPackageName: 'com.awais.bloodlink'`, with attribution always
  visible.
- Imports use `package:material_ui/material_ui.dart`, never
  `flutter/material.dart`.
- Copy that is fixed:
  - the rationale: "BloodLink uses your location only while the app is
    open, to find requests near you. It never leaves your phone."
  - the disclaimer: `MedicalConfig.eligibilityDisclaimer`.

## Review Focus

1. **The GPS stream errors, or permission is revoked mid-session.** The app
   falls back to the picked area, or to "Set your location". It does not
   crash or keep spinning. (Task 3)
2. **A donor profile with no blood group** (legacy or bad data). "For me"
   shows the blocker "Add your blood group" and does not crash. (Task 1)
3. **`lastDonationAt` in the future** (clock skew). The donor counts as not
   eligible, and the countdown never shows negative days. (Task 1)
4. **Phase 2 requests without `geo`.** They never appear in "For me". They
   appear in "All" with no band and do not crash. (Tasks 2 and 4)
5. **A stored area hospital id that is no longer in the catalog.** It is
   treated as no location, and Settings offers to pick again. (Task 3)

---

### Task 1: Medical values, geo math, matcher (pure Dart)

**Files:**
- Modify: `lib/core/config/medical_config.dart`
- Create: `lib/core/geo/geo_coord.dart`, `lib/features/matching/domain/eligibility.dart`, `lib/features/matching/domain/distance_band.dart`, `lib/features/matching/domain/matcher.dart`
- Test: `test/core/geo/geo_coord_test.dart`, `test/features/matching/domain/*_test.dart`

**Interfaces:**
- Produces:
  - `class GeoCoord { const GeoCoord(this.lat, this.lng); double distanceKmTo(GeoCoord other) }`. Uses haversine with Earth radius 6371.0088 km.
  - `MedicalConfig.redCellDonors: Map<BloodGroup, Set<BloodGroup>>`.
  - `MedicalConfig.canGiveRedCells(BloodGroup donor, BloodGroup recipient) -> bool`.
  - `MedicalConfig.minDaysBetweenWholeBloodDonations = 84`.
  - `DateTime? nextEligibleDate(DateTime? lastDonationAt)`. Returns null when never donated; otherwise the day of the last donation plus 84 days.
  - `bool isEligibleOn(DateTime? lastDonationAt, DateTime now)`.
  - `int daysUntilEligible(DateTime? lastDonationAt, DateTime now)`. Returns 0 when eligible; otherwise the remaining days, rounded up, never negative.
  - `enum DistanceBand { under2('Under 2 km'), from2to5('2–5 km'), from5to10('5–10 km'), from10to20('10–20 km'), over20('Over 20 km'); final String label; static DistanceBand fromKm(double km) }`. Boundaries: under 2 is under2; 2 up to (not including) 5 is from2to5, and so on.
  - `enum MatchBlocker { notDonor, noBloodGroup, unavailable, notEligible, noLocation }`.
  - `class Match { final BloodRequest request; final double distanceKm; DistanceBand get band }`.
  - `MatchBlocker? matchBlocker(UserProfile me, {required GeoCoord? at, required DateTime now})`. Checks run in the enum's order, and the first failure is returned.
  - `List<Match> findMatches({required UserProfile me, required GeoCoord at, required Iterable<BloodRequest> requests, required double radiusKm, required DateTime now})`. It drops requests that are not live, are your own, have no location, are beyond the radius, or are incompatible. It sorts by urgency index, then distance, then expiresAt.
- Consumes: `BloodRequest.location` (`GeoCoord?`) from Task 2. Add the field in this task: it is optional, defaults to null, and Task 2 wires it.

- [ ] **Step 1: Write the failing tests**
  - `canGiveRedCells`: check all 64 pairs against the spec table. Examples: O− gives to every group; AB+ gives only to AB+; A+ gives to A+ and AB+ only.
  - `distanceKmTo`: the PIMS (33.7014, 73.0476) to Holy Family (33.6406, 73.0779) distance is about 7.4 km, within ±0.3 km. The same point gives 0.
  - `DistanceBand.fromKm`: 0 and 1.99 give under2; 2.0 and 4.99 give from2to5; 5 gives from5to10; 10 gives from10to20; 20 gives over20.
  - Eligibility: a null last donation means eligible with 0 days. A donation 83 days ago means not eligible with 1 day left. 84 days ago means eligible. A donation 10 days in the future means not eligible, with daysUntil equal to 94 (Review Focus 3).
  - `matchBlocker`: requester gives notDonor; a donor with null blood group gives noBloodGroup (Review Focus 2); available false gives unavailable; donated 10 days ago gives notEligible; at null gives noLocation; an ok profile gives null.
  - `findMatches`: an O− donor at Holy Family sees an A+ request at PIMS. It excludes their own request, a request with no location, a closed request, a lapsed request, one beyond 5 km when the radius is 5, and an AB+ donor's request for O+. The order is critical before high; within the same urgency, nearer first.

- [ ] **Step 2: Run** `flutter test test/core/geo test/features/matching`. Expected: they FAIL to compile, because the symbols are missing.
- [ ] **Step 3: Implement** the files above. Add the spec's TODO(verify) comments to the table and the interval, citing the PBTA FAQ's 12-week / 56-day conflict.
- [ ] **Step 4: Run** the same tests. Expected: all PASS.
- [ ] **Step 5: Commit** `feat(matching): compatibility, eligibility, distance bands, matcher`.

### Task 2: Requests carry `geo`; radius query; rules v3

**Files:**
- Modify: `pubspec.yaml` (add geoflutterfire_plus ^0.2.0), `lib/features/requests/domain/blood_request.dart`, `lib/features/requests/domain/request_repository.dart`, `lib/features/requests/data/firestore_request_repository.dart`, `lib/features/requests/presentation/new_request_screen.dart`, `lib/features/requests/presentation/request_providers.dart`, `test/support/fakes.dart`, `firestore/firestore.rules`, `firestore/test/requests.test.js`
- Test: `test/features/requests/data/firestore_request_repository_test.dart`

**Interfaces:**
- Produces:
  - `NewRequest.location` (`GeoCoord`, required).
  - `BloodRequest.location` (`GeoCoord?`).
  - `Hospital.coord` getter, returning `GeoCoord`.
  - `RequestRepository.watchNearby(GeoCoord center, double radiusKm) -> Stream<List<BloodRequest>>`. It returns every status; callers filter.
  - The Firestore field `geo: {geohash: String, geopoint: GeoPoint}`, written via `GeoFirePoint(GeoPoint(lat, lng)).data`.
  - `FakeRequestRepository.watchNearby` filters by `distanceKmTo <= radiusKm`.
- Consumes: `GeoCoord` (Task 1).

- [ ] **Step 1: Write the failing repository tests (fake_cloud_firestore).**
  - `create` writes `geo.geohash` equal to `GeoFirePoint(GeoPoint(33.6406, 73.0779)).geohash`, and `geo.geopoint` equal to that GeoPoint.
  - `_fromDoc` maps `geo.geopoint` to `location`. A document with no `geo` maps to `location == null` and is still returned (Review Focus 4).
  - `watchNearby(PIMS, 10)` returns a request at Holy Family (about 7 km) but not one at a point 30 km away.
- [ ] **Step 2: Run** `flutter test test/features/requests/data`. Expected: FAIL.
- [ ] **Step 3: Implement.**
  - `watchNearby` uses `GeoCollectionReference(_requests).subscribeWithin(center: GeoFirePoint(GeoPoint(...)), radiusInKm: r, field: 'geo', geopointFrom: (d) => (d['geo'] as Map)['geopoint'] as GeoPoint, strictMode: true)`. Map the results through `_fromDoc`, and add no `where` clause.
  - The new-request screen passes `_hospital!.coord`.
  - Add `nearbyRequestsProvider = StreamProvider.family<List<BloodRequest>, ({GeoCoord center, double radiusKm})>`. GeoCoord needs `==` and `hashCode`.
- [ ] **Step 4: Run** `flutter test`. Expected: all PASS; existing flow tests still pass.
- [ ] **Step 5: Rules v3 tests first** in `firestore/test/requests.test.js`.
  - `newRequest()` gains a valid `geo` (`{geohash: 'tmzu3b2x5', geopoint: new GeoPoint(33.6406, 73.0779)}`).
  - New cases:
    - refuses a request without `geo`
    - refuses `geo` with an extra key
    - refuses `geohash: 5`
    - refuses `geopoint: 'here'`
    - refuses a `geohash` of 13 characters
    - the owner cannot change `geo` on close (already covered by `affectedKeys`; assert it)
  - Run `npm test` in `firestore/`. Expected: the new refusals pass only after the rules change, and the valid-geo create FAILS before it.
- [ ] **Step 6: Rules.** In `validNewRequest`, add `'geo'` to both `hasOnly` and `hasAll`, and add:
  ```
  && data.geo is map
  && data.geo.keys().hasOnly(['geohash', 'geopoint'])
  && data.geo.keys().hasAll(['geohash', 'geopoint'])
  && data.geo.geohash is string
  && data.geo.geohash.size() >= 1 && data.geo.geohash.size() <= 12
  && data.geo.geopoint is latlng
  ```
  Change the header to v3. Run `npm test`. Expected: all PASS.
- [ ] **Step 7: Commit** `feat(requests): hospital geo on requests, radius query, rules v3`.

### Task 3: Location access, my location, settings storage, permission sheet

**Files:**
- Modify: `pubspec.yaml` (geolocator ^14.2.0), `android/app/src/main/AndroidManifest.xml` (`ACCESS_COARSE_LOCATION`, `ACCESS_FINE_LOCATION`), `lib/core/storage/local_settings.dart`, `test/support/fakes.dart`, `test/support/pump_app.dart`, `lib/features/requests/presentation/new_request_screen.dart` (use the extracted picker)
- Create: `lib/features/location/domain/location_service.dart`, `lib/features/location/data/geolocator_location_service.dart`, `lib/features/location/presentation/location_providers.dart`, `lib/features/location/presentation/location_sheet.dart`, `lib/features/hospitals/presentation/hospital_picker.dart`
- Test: `test/features/location/location_providers_test.dart`, `test/features/location/location_sheet_test.dart`

**Interfaces:**
- Produces:
  - `enum LocationAccess { granted, denied, deniedForever, serviceOff }`.
  - `abstract interface class LocationService { Future<LocationAccess> check(); Future<LocationAccess> request(); Stream<GeoCoord> positions(); Future<void> openAppSettings(); Future<void> openLocationSettings(); }`.
  - The geolocator implementation:
    - `positions()` uses `getPositionStream(locationSettings: LocationSettings(accuracy: LocationAccuracy.medium, distanceFilter: 250))`.
    - Permission maps as: `whileInUse` or `always` → granted; `deniedForever` → deniedForever; anything else → denied; service off → serviceOff.
    - TODO(verify) the exact enum names when adding the package.
  - `LocalSettings` additions: `String? areaHospitalId`, `Future<void> setAreaHospitalId(String? id)`, `int matchRadiusKm` (default 10), `Future<void> setMatchRadiusKm(int km)`. The pref keys `area_hospital_id` and `match_radius_km` are added to the allowList.
  - `enum LocationSource { gps, area }`; `class MyLocation { GeoCoord coord; LocationSource source; String? areaName }`.
  - `locationServiceProvider` (`Provider<LocationService>`).
  - `locationAccessProvider` (`AsyncNotifierProvider<LocationAccessController, LocationAccess>` with `Future<void> request()` and `Future<void> recheck()`).
  - `gpsPositionProvider` (`StreamProvider<GeoCoord?>`). It emits only when granted, and maps errors to null (Review Focus 1).
  - `areaHospitalIdProvider` (`NotifierProvider<…, String?>` with `set(String?)`).
  - `matchRadiusKmProvider` (`NotifierProvider<…, int>` with `set(int)`).
  - `myLocationProvider` (`Provider<MyLocation?>`). It prefers GPS; then the area hospital, looked up in `hospitalCatalogProvider` (an unknown id gives null, Review Focus 5); otherwise null.
  - `Future<Hospital?> showHospitalPicker(BuildContext context)`, moved out of the new-request screen unchanged.
  - `Future<void> showLocationSheet(BuildContext context)`.
  - `FakeLocationService` with settable `access`, a `StreamController<GeoCoord>` for positions, and call counters. `pumpApp` gains `location:` (default: denied, no positions).

- [ ] **Step 1: Write the failing provider tests** (`ProviderContainer.test` with fakes).
  - Granted with position P gives `myLocation.source == gps` and coord P.
  - Denied, with area `rawalpindi-holy-family-hospital`, gives source area with Holy Family's coord and areaName.
  - Denied with no area gives null.
  - An area id `gone-hospital` gives null.
  - A positions stream error falls back to the area.
  - `matchRadiusKm` defaults to 10 and `set(20)` persists to the fake settings.
- [ ] **Step 2: Write the failing sheet tests.** The sheet shows the rationale copy verbatim.
  - **Allow:** calls `request()` once; when the result is granted, the sheet closes.
  - **Denied forever:** the primary button reads "Open settings" and calls `openAppSettings`.
  - **Service off:** the primary button reads "Turn on location" and calls `openLocationSettings`.
  - **Pick my area:** choosing "CDA Hospital" stores its id.
  - **Not now:** closes and stores nothing.
- [ ] **Step 3: Run** `flutter test test/features/location`. Expected: FAIL.
- [ ] **Step 4: Implement** the files listed. Add the manifest permissions.
- [ ] **Step 5: Run** `flutter test`. Expected: all PASS.
- [ ] **Step 6: Commit** `feat(location): permission flow, my location, area fallback, radius setting`.

### Task 4: Matching in the Requests tab: chips, bands, banner, badge, detail

**Files:**
- Create: `lib/features/matching/presentation/match_providers.dart`, `lib/features/matching/presentation/new_match_listener.dart`
- Modify: `lib/features/requests/presentation/requests_feed_screen.dart`, `request_card.dart`, `request_detail_screen.dart`, `lib/app/shell/app_shell.dart`
- Test: `test/app/matching_flow_test.dart`

**Interfaces:**
- Produces:
  - `class MatchState { final MatchBlocker? blocker; final List<Match> matches; final DateTime? eligibleOn; }`.
  - `matchStateProvider` (`Provider<AsyncValue<MatchState>>`). It combines the session profile, `myLocationProvider`, `matchRadiusKmProvider`, `nearbyRequestsProvider`, `nowProvider` and `findMatches`.
  - `matchCountProvider` (`Provider<int>`).
  - `RequestCard` gains `DistanceBand? band`, shown as "~2–5 km away".
  - `NewMatchListener` (a widget wrapping the shell body). After the first data load, any newly seen match id shows a SnackBar: "New {group} request · {band} · {hospital}", with the action **View** going to `AppRoutes.requestDetail(id)`.
- Consumes: Task 1's matcher, Task 2's `nearbyRequestsProvider`, Task 3's `myLocationProvider` and `matchRadiusKmProvider`.

- [ ] **Step 1: Write the failing widget tests** (pumpApp with fake location granted at Holy Family; profile O−, available, never donated).
  - The Requests tab shows the chips "For me" and "All", with "For me" selected. An A+ request at PIMS shows "~5–10 km away". A request 30 km away is absent from "For me" and present in "All".
  - A Phase 2 request with no location is absent from "For me". In "All" it shows no band (Review Focus 4).
  - A requester-only profile shows no chips and lists all requests.
  - Each empty state:
    - no location: "Set your location" (its button opens the sheet)
    - unavailable: "You're marked unavailable"
    - not eligible: "Eligible again on {formatDate}"
    - no blood group: "Add your blood group"
    - none: "No matching requests nearby"
  - The Requests destination shows a Badge with "1". After the fake repository adds a second matching request, a SnackBar containing "New B+ request" appears, and tapping View opens its detail.
  - Detail shows "About 5–10 km from you".
- [ ] **Step 2: Run.** Expected: FAIL.
- [ ] **Step 3: Implement.**
  - "For me" lists `MatchState.matches`. "All" keeps `requestFeedProvider` and adds bands when the location is known.
  - The chip choice is local widget state.
- [ ] **Step 4: Run** `flutter test`. Expected: all PASS.
- [ ] **Step 5: Commit** `feat(matching): For me feed, distance bands, new-match alerts, tab badge`.

### Task 5: Radar map, Donate countdown, Settings

**Files:**
- Modify: `pubspec.yaml` (flutter_map ^8.4.0, latlong2 ^0.10.1), `lib/features/radar/presentation/radar_screen.dart`, `lib/features/donate/presentation/donate_screen.dart`, `lib/features/settings/presentation/settings_screen.dart`, `test/support/pump_app.dart`
- Create: `lib/features/radar/presentation/map_tiles.dart`
- Test: `test/app/radar_donate_settings_test.dart`

**Interfaces:**
- Produces:
  - `mapTileLayerProvider` (`Provider<Widget>`), returning `TileLayer(urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png', userAgentPackageName: 'com.awais.bloodlink')`. `pumpApp` overrides it with `const SizedBox.shrink()`, so tests make no network calls.
  - Marker keys: `Key('hospital-<id>')`, `Key('match-<requestId>')`, `Key('my-location')`.
- Consumes: `matchStateProvider`, `myLocationProvider`, `hospitalCatalogProvider`, `showLocationSheet`, `daysUntilEligible` and `nextEligibleDate`.

- [ ] **Step 1: Write the failing tests.**
  - **Radar:**
    - shows a `FlutterMap`, all 21 hospital markers, one match marker with the label "A+", and `my-location`
    - tapping the match marker opens the detail
    - with no location: no `my-location`, and a "Set location" button that opens the sheet
    - the text "© OpenStreetMap contributors" is present
  - **Donate:** never donated shows "You can donate now". Donated 30 days ago (relative to testNow) shows "Eligible again in 54 days" with the date. The disclaimer is present.
  - **Settings:**
    - "Match radius" segments 5/10/20, where choosing 20 persists
    - "My area" shows "Not set", and after picking it shows "CDA Hospital"
    - **Clear** removes it
- [ ] **Step 2: Run.** Expected: FAIL.
- [ ] **Step 3: Implement.**
  - The map centres on `myLocation` at zoom 13, else on `GeoCoord(33.6500, 73.0700)` at zoom 11.
  - Attribution uses `RichAttributionWidget` with `TextSourceAttribution('OpenStreetMap contributors')`. TODO(verify) the constructor when adding the package.
  - Match markers reuse `BloodGroupBadge` without a heroTag. The feed owns the Hero.
- [ ] **Step 4: Run** `flutter test`. Expected: all PASS.
- [ ] **Step 5: Commit** `feat(radar): live OSM radar map, donate countdown, radius and area settings`.

### Task 6: Verify, ship, report

- [ ] `dart format --output=none --set-exit-if-changed lib test`, `flutter analyze`, `flutter test`. All clean.
- [ ] Rules: `npm test` in `firestore/` (Java 25, Node 24). All PASS.
- [ ] Bump `pubspec.yaml` to `0.4.0+4`. Update the README status table (Phase 3 Done, Phase 4 Next), the rules summary (geo) and a location-privacy note. Tick this plan.
- [ ] `flutter build apk --release --target-platform android-arm64`. Verify:
  - the signer SHA-1 is `a55b0bac…a120`
  - the version is 0.4.0
  - `aapt2 dump badging` lists both location permissions
- [ ] Commit, push, and check that both CI jobs are green. Send the APK.
- [ ] Report to the owner: rules v3 paste steps, on-phone checks (permission prompt, "For me" with two phones, radar tiles), assumptions and open items. Ask before Phase 4.
