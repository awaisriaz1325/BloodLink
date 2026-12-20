# Phase 4 — Responses and arrival Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Donors offer help, requesters confirm, both see each other's
number, the donor's trip shows as a band and ETA, arrival is detected, and
a confirmed donation is counted once on the donor's Impact tab.

**Architecture:**
- A `requests/{rid}/responses/{donorUid}` status machine, with a
  `contacts/{uid}` subcollection that each side writes for themselves.
- Rules v4 enforce every transition, the self-share and the counting batch.
- On the donor's phone, a host widget in the shell does two jobs: it runs
  trip tracking (precise position, then band, ETA, throttled writes and
  auto-arrive), and it counts confirmed donations.

**Tech Stack:** Flutter 3.50.3, Riverpod 3, cloud_firestore 7, geolocator
14, flutter_map 8, url_launcher ^6.3.3, fake_cloud_firestore, and the
Firestore emulator.

**Spec:** `docs/superpowers/specs/2026-12-20-phase-4-responses-arrival-design.md`

## Global Constraints

- Wire status names: `offered`, `confirmed`, `declined`, `en_route`,
  `arrived`, `donated`, `cancelled`.
- Wire band names are the `DistanceBand` enum names (`under2` …
  `over20`).
- The donor's coordinates never go to Firestore. Only `liveBand` and
  `etaMinutes` do.
- Values: `arrivalRadiusMeters = 150`, `citySpeedKmh = 25`,
  `progressWriteInterval = 30 s`, and `livesPerDonation = 3` (marked
  TODO(verify), shown as "up to").
- Badges (count thresholds): First donation 1, Regular 3, Hero 5,
  Champion 10, plus Critical responder for `criticalCount >= 1`.
- Fixed copy:
  - "Your number is shared only if the requester confirms you."
  - ETA "about N min"
  - live line "~{band} away · about N min"
- No collection-group queries, no new index, no Functions. Imports come
  from `package:material_ui/material_ui.dart`.

## Review Focus

1. **The request is closed or lapses while a donor is mid-trip.** The donor
   sees "This request was closed", trip tracking stops, and no further
   writes are attempted. (Task 3)
2. **The donor has no private contact doc,** for example a legacy account.
   "I can help" shows "Add your phone number in your profile first" and
   writes nothing. (Task 3)
3. **The app restarts mid-trip.** The trip resumes from the stored offered
   ids and the response status, and there is no duplicate count after a
   restart (`counted` guard). (Tasks 2 and 3)
4. **GPS is unavailable during a trip.** No progress writes are made;
   **I'm here** still works, and the requester keeps the last band.
   (Task 3)
5. **Two donors are confirmed on a 1-unit request.** This is allowed. The
   units line reads "2 of 1 units covered" capped as "All units covered",
   and Confirm stays available. (Task 4)

---

### Task 1: Domain — responses, trip math, impact

**Files:**
- Create: `lib/features/responses/domain/donor_response.dart`, `lib/features/responses/domain/trip_math.dart`, `lib/features/impact/domain/impact.dart`
- Modify: `lib/core/config/medical_config.dart` (`livesPerDonation`), `lib/features/profile/domain/user_profile.dart` (`donationCount`, `criticalCount`, both defaulting to 0), `lib/features/profile/data/firestore_profile_repository.dart` (map them)
- Test: `test/features/responses/domain/*_test.dart`, `test/features/impact/domain/impact_test.dart`

**Interfaces (Produces):**
- `enum ResponseStatus { offered, confirmed, declined, enRoute, arrived, donated, cancelled }`.
  - `String get wire` (`enRoute` gives `'en_route'`, the rest use their
    name); `static ResponseStatus? fromWire(String?)`; `String label`.
  - Labels: "Waiting for confirmation", "Confirmed", "Declined",
    "On my way", "Arrived", "Donated", "Cancelled".
- `enum Side { donor, requester }`.
- `class ContactCard { const ContactCard({required String name, required String phone}); }`.
  - `String get whatsAppDigits` (the phone without `+`).
- `class DonorResponse`, with these fields:
  - `requestId`, `donorUid`, `donorName`
  - `BloodGroup bloodGroup`, `DistanceBand offerBand`, `ResponseStatus status`
  - `DistanceBand? liveBand`, `int? etaMinutes`, `Side? cancelledBy`
  - `bool counted`, `DateTime updatedAt`
- `DonorResponse` getters:
  - `bool get isActive`: confirmed, enRoute or arrived
  - `bool get isOpen`: offered or isActive
  - `bool get contactsVisible`: isActive or donated
- `abstract final class TripConfig`: `arrivalRadiusMeters = 150`, `citySpeedKmh = 25`, `progressWriteInterval = Duration(seconds: 30)`.
- `int etaMinutes(double km)`: `(km / 25 * 60).ceil()`, minimum 1. Returns 0 when km is 0.
- `bool hasArrived(double km)`: true when `km * 1000 <= 150`.
- `class ProgressThrottle`:
  - `bool shouldWrite({required DistanceBand band, required int eta, required DateTime now})` returns true when band or eta differs from the last write **and** 30 s have passed since it. The first call is always true.
  - `void recordWrite(...)`.
- `enum ImpactBadge { firstDonation('First donation', 1), regular('Regular', 3), hero('Hero', 5), champion('Champion', 10), criticalResponder('Critical responder', 0) }`.
- `class Impact`, built by `Impact.of(UserProfile)`:
  - `donations`
  - `livesUpTo` = donations × 3
  - `List<ImpactBadge> earned` and `List<ImpactBadge> locked`

- [ ] **Step 1: Write failing tests.**
  - `ResponseStatus.fromWire('en_route') == enRoute`, `enRoute.wire == 'en_route'`, `fromWire('x') == null`.
  - `etaMinutes`: 0 → 0; 0.1 → 1; 5 → 12; 10.1 → 25.
  - `hasArrived`: 0.149 → true; 0.150 → true; 0.151 → false.
  - Throttle:
    - The first call is true. The same band and eta 40 s later is false.
    - A new band 10 s after a write is false; the same new band 31 s after
      the write is true.
  - `Impact.of`:
    - 0 donations: nothing earned, livesUpTo 0.
    - 3 donations: First donation and Regular earned, livesUpTo 9.
    - `criticalCount` 1: Critical responder earned.
  - `ContactCard('Sara', '+923001234567').whatsAppDigits == '923001234567'`.
  - Profile repository: maps `donationCount` 4 and `criticalCount` 1; a
    missing field maps to 0.
- [ ] **Step 2: Run** `flutter test test/features/responses test/features/impact test/features/profile`. Expected: FAIL.
- [ ] **Step 3: Implement.**
- [ ] **Step 4: Run.** Expected: PASS. Then run `flutter test` (all).
- [ ] **Step 5: Commit** `feat(responses): response model, trip math, impact badges`.

### Task 2: Response repository and rules v4

**Files:**
- Create: `lib/features/responses/domain/response_repository.dart`, `lib/features/responses/data/firestore_response_repository.dart`
- Modify: `lib/features/profile/domain/profile_repository.dart` + Firestore impl (`Future<String?> readPhone(String uid)`), `test/support/fakes.dart` (`FakeResponseRepository`, and `FakeProfileRepository.phones`), `test/support/pump_app.dart` (`responses:`), `firestore/firestore.rules`, `firestore/test/responses.test.js` (new), `firestore/test/rules.test.js` (counts can't be edited)
- Test: `test/features/responses/data/firestore_response_repository_test.dart`

**Interfaces (Produces): `abstract interface class ResponseRepository`**
- `Stream<List<DonorResponse>> watchResponses(String requestId)`
- `Stream<DonorResponse?> watchResponse(String requestId, String donorUid)`
- `Stream<ContactCard?> watchContact(String requestId, String donorUid, String ofUid)`. Emits null when it is missing or unreadable; a permission error maps to null.
- `Future<void> offer({required BloodRequest request, required String donorUid, required String donorName, required BloodGroup bloodGroup, required DistanceBand band, required ContactCard myContact})`. A batch: the response (`status: offered`, `liveBand: null`, `etaMinutes: null`, `cancelledBy: null`, `counted: false`, timestamps) plus `contacts/{donorUid}`.
- `Future<void> confirm(DonorResponse r, {required String requesterUid, required ContactCard myContact})`. A batch: status, then `contacts/{requesterUid}`.
- `Future<void> decline(DonorResponse r)`
- `Future<void> setStatus(DonorResponse r, ResponseStatus to)`. Used for enRoute, arrived and donated. Moving to arrived or donated also clears `liveBand` and `etaMinutes`.
- `Future<void> updateProgress(DonorResponse r, {required DistanceBand band, required int etaMinutes})`
- `Future<void> cancel(DonorResponse r, Side by)`
- `Future<void> countDonation(DonorResponse r, {required bool critical})`. A batch:
  - response: `counted: true` and updatedAt
  - `users/{donorUid}`: `donationCount` increment 1, `criticalCount` increment (1 if critical, else 0), `lastDonationAt` serverTimestamp, `lastCountedRequestId: requestId`, updatedAt
- `responseRepositoryProvider`.

**Rules v4 (in `firestore.rules`):**
- **Helpers:** `canGive(donorGroup, recipientGroup)` (a map literal of the red-cell table, identical to `MedicalConfig`), `validBand(b)`, `myPhone()` (which is `get(users/auth.uid/private/contact).data.phone`).
- **`match /requests/{rid}/responses/{donorUid}`:**
  - read: `isSelf(donorUid)` or `get(request).requesterUid == auth.uid`.
  - Create, update and delete follow the spec's status-machine table exactly.
  - Every update keeps `donorUid`, `donorName`, `bloodGroup`, `offerBand` and `createdAt` unchanged, with `updatedAt == request.time`.
- **`match .../contacts/{uid}`:**
  - write (create only): `isSelf(uid)`, keys `{name, phone}`, `phone == myPhone()`, name 1–30. The donor writes when `getAfter(response).status == 'offered'`; the requester writes when `getAfter(response).status == 'confirmed'`, and must be the request's requester.
  - read: you are the donor or the requester, and `get(response).status in ['confirmed', 'en_route', 'arrived', 'donated']`.
  - No update or delete.
- **`users/{uid}`:**
  - `validProfile` allows `donationCount`, `criticalCount` and `lastCountedRequestId`.
  - A normal update keeps all three unchanged (`get(k, 0)` comparisons).
  - The counting update is allowed when, and only when:
    - `donationCount == old + 1`
    - `criticalCount == old + (0|1)`
    - `lastCountedRequestId` is the rid
    - the response at that rid has `status donated`, `counted == false` before and `true` in `getAfter`
    - `lastDonationAt == request.time`

- [ ] **Step 1: Write failing repository tests** (fake_cloud_firestore).
  - `offer` writes the response fields exactly, and `contacts/{donor}` = `{name, phone}`.
  - `confirm` writes status and `contacts/{requester}`.
  - `updateProgress` writes `liveBand: 'from2to5'` and `etaMinutes: 8`.
  - `setStatus(arrived)` nulls liveBand and eta.
  - `cancel(donor)` sets `cancelledBy: 'donor'`.
  - `countDonation(critical: true)` sets counted, `donationCount` 1, `criticalCount` 1 and `lastCountedRequestId`.
  - `watchResponses` maps `en_route` to `enRoute`.
  - A malformed document is skipped.
- [ ] **Step 2: Run.** Expected: FAIL. **Step 3: Implement** the repository, fakes and `readPhone`. **Step 4: Run.** Expected: PASS.
- [ ] **Step 5: Write failing rules tests** in `firestore/test/responses.test.js`. Seed with rules off: profiles (donor O−, available, never donated; requester), private contacts, an open request by the requester with A+.
  - **Offering:**
    - the app's offer batch passes
    - refused: offering on your own request, a closed request, or a lapsed request
    - refused: offering while unavailable, or 30 days after a donation
    - refused: a blood group that differs from your profile, or an AB+ donor on an O+ request
    - refused: an offer without the contact, or with a contact phone that isn't yours
  - **Contacts:**
    - The requester can't read the donor's contact while offered.
    - After confirm (the batch with the requester's contact), both read both. A third user reads neither.
    - After cancel, neither can read.
  - **Who moves what:**
    - Only the requester confirms, declines or marks donated.
    - Only the donor goes en_route or arrived.
    - En-route updates touching `status` or `bloodGroup` are refused; a band and eta update passes.
    - `donorName` can't be changed.
    - Either side cancels with the right `cancelledBy` value; the wrong value is refused.
    - Decline, then the donor sets `offered` again: refused.
  - **Counting:**
    - The app's count batch passes once; a second time is refused.
    - It is refused while the response is not donated, and refused with +2.
    - A profile save that changes `donationCount` is refused (in `rules.test.js`).
- [ ] **Step 6: Run** `npm test`. Expected: the new tests FAIL.
- [ ] **Step 7: Write rules v4.** Run `npm test`. Expected: all PASS.
- [ ] **Step 8: Commit** `feat(responses): response repository, self-shared contacts, rules v4`.

### Task 3: Donor flow — offer, trip, arrival, counting

**Files:**
- Modify: `pubspec.yaml` (url_launcher ^6.3.3), `android/app/src/main/AndroidManifest.xml` (`<queries>` for `tel` and `https`), `lib/core/storage/local_settings.dart` (offered and dismissed id sets), `lib/features/location/domain/location_service.dart` + impl (`positions({bool precise = false})`; precise means high accuracy with a 25 m filter), `lib/features/matching/presentation/match_providers.dart` (exclude dismissed ids), `lib/features/requests/presentation/request_detail_screen.dart`, `lib/features/requests/presentation/requests_feed_screen.dart` (trip banner), `lib/app/shell/app_shell.dart` (host)
- Create: `lib/features/responses/presentation/response_providers.dart`, `lib/features/responses/presentation/donor_response_panel.dart`, `lib/features/responses/presentation/contact_actions.dart`, `lib/features/responses/presentation/trip_host.dart`
- Test: `test/app/donor_flow_test.dart`, `test/features/responses/trip_host_test.dart`

**Interfaces:**
- **Produces:**
  - `LocalSettings`: `Set<String> offeredRequestIds`, `Future<void> addOfferedRequest(String)`, `Future<void> removeOfferedRequest(String)`, `Set<String> dismissedRequestIds`, `Future<void> dismissRequest(String)`. Pref keys: `offered_request_ids` and `dismissed_request_ids` (string lists).
  - `offeredRequestIdsProvider` and `dismissedRequestIdsProvider` (Notifiers with add, remove and dismiss).
  - `myResponseProvider` (`StreamProvider.family<DonorResponse?, String>` keyed by requestId, for the signed-in user).
  - `myActiveTripsProvider` (`Provider<List<DonorResponse>>`): offered ids whose response `isActive`.
  - `ContactActions(contact: ContactCard)`: **Call** (`tel:`) and **WhatsApp** (`https://wa.me/<digits>`). Launching goes through `urlLauncherProvider` (`Provider<Future<bool> Function(Uri)>`), which tests override.
  - `TripHost(child)`. For each active `enRoute` trip:
    - It listens to `positions(precise: true)` and computes km to the request's location.
    - Within 150 m it calls `setStatus(arrived)`.
    - Otherwise it calls `updateProgress` when `ProgressThrottle.shouldWrite` is true.
    - When a request is not live (closed or lapsed), it stops.
    - For each response that is `donated` and not `counted`, it calls `countDonation` once per id per app run (`critical` comes from the request's urgency).
- **Consumes:** Task 1 and Task 2 interfaces; `myLocationProvider`, `findMatches` and `DistanceBand`.

- [ ] **Step 1: Write failing widget tests** (`donor_flow_test.dart`). The donor is O− at the Holy Family area; there is an A+ request at PIMS by `req1`; the fake phone is `+923001234567`.
  - The detail shows "I can help" and the exact consent note. Tapping it means:
    - the fake repository gets an `offer` with band from5to10 and `myContact.phone` `+923001234567`
    - the panel shows "Waiting for confirmation"
    - the offered id is stored
  - The fake has no phone: "I can help" shows "Add your phone number in your profile first", and no offer is made (Review Focus 2).
  - "Not for me": the request disappears from "For me", and the id is stored as dismissed.
  - Once the fake sets the response to `confirmed` with the requester contact `('Ali', '+923331112222')`, the panel shows "Ali", "+923331112222", **Call** and **WhatsApp**. Tapping WhatsApp launches `https://wa.me/923331112222`.
  - "On my way" calls `setStatus(enRoute)`. The Requests tab shows the banner "Your trip to PIMS · On my way".
  - "I'm here" calls `setStatus(arrived)`.
  - "Cancel" with a confirm dialog calls `cancel(Side.donor)`.
  - The request is closed by its owner mid-trip: the panel shows "This request was closed", and there are no more progress writes (Review Focus 1).
- [ ] **Step 2: Write failing `trip_host_test.dart`** (ProviderContainer, fake location and fake responses):
  - **Positions:**
    - A position 3 km away writes band from2to5 with eta 8.
    - The same band 10 s later writes nothing.
    - A position 100 m from the hospital calls `setStatus(arrived)`.
  - **No GPS:** a positions error leads to no writes and no crash (Review Focus 4).
  - **Counting:**
    - A response that is donated and not counted calls `countDonation` once, even after two emissions.
    - Rebuilding the host after a restart, with `counted` true, calls nothing (Review Focus 3).
- [ ] **Step 3: Run.** Expected: FAIL. **Step 4: Implement.** **Step 5: Run** `flutter test`. Expected: all PASS.
- [ ] **Step 6: Commit** `feat(responses): donor offer, contact, trip tracking, auto-arrive, counting`.

### Task 4: Requester flow and radar rings

**Files:**
- Create: `lib/features/responses/presentation/requester_offers_section.dart`
- Modify: `request_detail_screen.dart`, `lib/features/radar/presentation/radar_screen.dart`
- Test: `test/app/requester_flow_test.dart`

**Interfaces:**
- **Produces:**
  - `requestResponsesProvider` (`StreamProvider.family<List<DonorResponse>, String>`).
  - `String unitsCoveredLabel(int covered, int units)`: "None covered yet", "1 of 3 units covered", or "All units covered" when covered ≥ units.
  - Radar keys: `Key('trip-destination')`, `Key('ring-<donorUid>')`.
- **Consumes:** Tasks 2 and 3 (`ContactActions`, `urlLauncherProvider`).

- [ ] **Step 1: Write failing widget tests.** The requester owns an A+, 2-unit request at PIMS; the fake has an offer from `d1` (Sara, O−, from5to10).
  - The detail shows "Offers", "Sara · O− · 5–10 km", "None covered yet", **Confirm** and **Decline**.
  - Confirm calls `confirm` with `myContact` = (requester first name, fake phone). The line becomes "1 of 2 units covered", and Sara's number with **Call** appears.
  - Decline calls `decline`. Sara shows "Declined" with no buttons.
  - The fake sets `enRoute` with liveBand from2to5 and eta 8: the detail shows "~2–5 km away · about 8 min". Radar shows `ring-d1` and no donor marker point.
  - Arrived shows "Arrived" and **Donation done**. Tapping it calls `setStatus(donated)`.
  - Two confirmed on a 1-unit request reads "All units covered", and Confirm is still shown for a third offer (Review Focus 5).
  - The donor's radar with an active trip shows `trip-destination` at PIMS.
- [ ] **Step 2: Run.** Expected: FAIL. **Step 3: Implement.** **Step 4: Run** `flutter test`. Expected: PASS.
- [ ] **Step 5: Commit** `feat(responses): requester offers, confirm, live trip status, radar rings`.

### Task 5: Impact tab

**Files:** Modify `lib/features/impact/presentation/impact_screen.dart`. Test: `test/app/impact_test.dart`.

- [ ] **Step 1: Write failing tests.**
  - A profile with `donationCount` 3 and `criticalCount` 1 shows "3 donations", "Up to 9 lives helped", the earned badges First donation, Regular and Critical responder, and the locked badges Hero and Champion.
  - The disclaimer is shown.
  - A requester-only profile shows "Impact is for donors".
- [ ] **Step 2: Run.** FAIL. **Step 3: Implement** the earned and locked badge cards, with semantics "Earned" or "Locked". **Step 4: Run.** PASS.
- [ ] **Step 5: Commit** `feat(impact): donations, lives helped, badges`.

### Task 6: Verify, ship, report

- [ ] Format, analyze and `flutter test` all clean; rules `npm test` all PASS.
- [ ] Bump the version to `0.5.0+5`. Update the README (status table: Phase 4 Done, Phase 5 Next; rules v4 summary; the contact-sharing note). Tick this plan; set the spec status to approved.
- [ ] Build the release arm64 APK. Verify the signer, the version 0.5.0, and that the manifest has `<queries>`. Commit, push, check CI is green, send the APK.
- [ ] Report the rules v4 paste steps and the two-phone script. Ask before Phase 5.
