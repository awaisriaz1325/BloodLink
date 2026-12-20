# Phase 3 — Location and matching: design

Date: 2026-12-20 · Status: draft, awaiting owner approval

## Intent

Make the spec's demo moment real on the free Spark plan. Phone B posts
"A+ needed, 2 units, Holy Family Hospital". Within seconds Phone A, a
compatible and available donor nearby, sees it marked "For me" with
"~2–5 km away" and no phone number. The Radar tab shows it on a live
OpenStreetMap map.

## Goals

- A location permission flow that explains itself before Android asks, and
  still works when permission is refused.
- Compatibility matching: blood type, distance, availability, and time since
  the last donation.
- A radius query on requests using geohashes (geoflutterfire_plus).
- Distance bands, never exact distances or coordinates of other people.
- A live Radar map: hospitals, matching requests, and your own position
  (drawn only on your phone).
- An in-app alert when a new match arrives while the app is open.

## Non-goals (later phases)

- Accepted donors on the map, en-route tracking, arrival geofence: Phase 4,
  because accepting a request does not exist yet.
- Push notifications while the app is closed, Cloud Function fan-out, the
  `matches/{id}` collection, and a "N donors nearby" count for requesters:
  Phase 7 (Blaze, ask first).
- Live hospital data from an API: Phase 6.

## Anti-goals (a failure even if it works)

- Any user's location, even coarse, readable by another user.
- A requester able to list or probe donors.
- Medical values presented as final; the blood bank decides eligibility.

## Approaches

| Approach | Trade-off | Decision |
|---|---|---|
| **Donor-side matching**: each donor's app compares open requests (already readable) with its own location and blood group | Free, private (donor location never leaves the phone). No alerts while the app is closed until Phase 7. | **Chosen by the owner** |
| Cloud Functions matching now | The spec's trusted path; enables push. Needs Blaze and a card (Medium risk); pulls Phase 7 forward. | Rejected for now |
| Requester-side search of donors | Every app could read donor locations. Breaks privacy rule 1 (High risk). | Ruled out |

## Design

### Location (`lib/features/location/`)

- `LocationService` interface over geolocator 14.2.0: service-enabled check,
  `checkPermission`, `requestPermission`, current position, position stream,
  `openAppSettings`. Tests use a fake.
- **Permission flow.** A rationale sheet first: "BloodLink uses your location
  only while the app is open, to find requests near you. It never leaves
  your phone." Then:
  - **Allow** asks Android.
  - **Not now** closes the sheet.
  - **Pick my area** opens the hospital list, and that hospital's coordinates
    become "my area".
  - If permission was refused permanently, the sheet's button opens app
    settings. If location services are off, it opens location settings.
- **Manifest.** Declares `ACCESS_COARSE_LOCATION` and `ACCESS_FINE_LOCATION`
  (fine is needed for Phase 4 arrival). Approximate location, which
  Android 12+ users can choose, is enough for distance bands.
- **`myLocationProvider`** holds `MyLocation(lat, lng, source: gps|area,
  areaHospitalId?)`.
  - GPS readings stay in memory only.
  - A picked area is saved in SharedPreferences on the device.
  - Nothing location-related is written to Firestore for donors.
- The position refreshes while the app is open, using a stream with a
  distance filter of about 250 m.

### Requests carry the hospital's location

- On posting, the app adds `geo: {geohash, geopoint}` from the curated
  hospital's coordinates. This is the shape geoflutterfire_plus expects
  (`GeoFirePoint.data`). Hospital locations are public, so this exposes no
  one.
- **Rules v3:**
  - `geo` is required on new requests.
  - It may hold only the keys `geohash` and `geopoint`.
  - `geohash` is a string of 1–12 characters and `geopoint` is a `latlng`.
  - Rules cannot check that the hash matches the point. That is Low risk:
    a mismatch only hides the request from radius results.
  - `geo` cannot change on update.
- Requests from Phase 2 have no `geo`. They still show under "All" but never
  under "For me".

### Radius query

- `GeoCollectionReference(requests).subscribeWithin(center: my location,
  radiusInKm: setting, field: 'geo', geopointFrom: ..., strictMode: true)`.
- No `where status == open` in the query. geoflutterfire_plus filters on a
  geohash range, and adding a status filter would need a composite index
  created in the console. The app filters out non-open and lapsed requests
  instead.
- Builder's note: closed requests are read too. That is fine at city scale
  and revisited in Phase 7.

### Matching (pure Dart, `lib/features/matching/domain/`)

A request matches me when all of these hold:

1. My role donates (donor or both) and I am marked available.
2. I am eligible: no `lastDonationAt`, or at least
   `minDaysBetweenWholeBloodDonations` days have passed.
3. My blood group can give red cells to the requested group (table below).
4. It is live (open and not past its deadline) and it is not my own.
5. It is within my radius.

Matches are sorted by urgency, then distance, then deadline.

**Distance bands:** "Under 2 km", "2–5 km", "5–10 km", "10–20 km".
Distances are computed on the phone (geolocator `distanceBetween`), shown
only as a band, and never stored.

**Radius setting:** 5, 10 or 20 km in Settings. The default is 10 km. It is
saved in SharedPreferences.

### Medical values (`lib/core/config/medical_config.dart`)

- **Red-cell compatibility, recipient ← donors:**

  | Recipient | Donors |
  |---|---|
  | O− | O− |
  | O+ | O+, O− |
  | A− | A−, O− |
  | A+ | A+, A−, O+, O− |
  | B− | B−, O− |
  | B+ | B+, B−, O+, O− |
  | AB− | AB−, A−, B−, O− |
  | AB+ | all |

  This is the standard ABO/RhD red-cell table. TODO(verify): cite an
  official transfusion-service source before launch.
- **`minDaysBetweenWholeBloodDonations = 84`** (12 weeks). TODO(verify): the
  Punjab Blood Transfusion Authority FAQ states both 12 weeks and 56 days.
  The longer value is used until an official figure is confirmed.
- The existing disclaimer stays visible: "Final eligibility is decided by
  the blood bank."

### Screens

- **Requests tab.**
  - "For me" and "All" chips. Donors and "both" users start on "For me";
    requester-only users see only "All".
  - Cards show the distance band when my location is known.
  - The "For me" empty states explain why it is empty: location not set
    (with a button to set it), marked unavailable, not yet eligible (with
    the date), or simply no matches nearby.
- **Alerts.**
  - When a new match appears after the first load, a banner shows
    "New A+ request · 2–5 km · Holy Family Hospital" with **View**.
  - The Requests tab shows a badge with the number of current matches.
- **Radar tab.** `FlutterMap` with OpenStreetMap tiles
  (`userAgentPackageName: com.awais.bloodlink`).
  - The map centres on my location, or on Rawalpindi–Islamabad at zoom 11.
  - Hospital pins are grey; matching requests are red pins with the blood
    group; my position is a blue dot.
  - Tapping a match opens its detail screen.
  - A "Set location" button appears when no location is known.
  - The © OpenStreetMap contributors attribution is always visible.
- **Donate tab.** Shows "You can donate now" or "Eligible again in N days
  (on DATE)", with the disclaimer.
- **Request detail.** Shows "About 2–5 km from you" when my location is
  known.
- **Settings.** Adds "Match radius", plus "My area", which shows the picked
  area and can clear it.

## Constraints

- Free Spark plan. No new Firebase services and no API keys.
- Packages, checked on pub.dev on 2026-12-20: geolocator ^14.2.0,
  geoflutterfire_plus ^0.2.0, flutter_map ^8.4.0, latlong2 ^0.10.1. The
  APIs used above were read from the package sources.
- OpenStreetMap tile usage policy: an identifying user agent, visible
  attribution, and no bulk downloading. The demo is light use. A full terms
  check is planned for Phase 6.
- The owner publishes rules v3 by pasting them into the console.

## Testing

- **Unit:**
  - the compatibility table, all 64 pairs
  - eligibility boundaries
  - distance bands at each boundary
  - the matcher's filters and ordering
  - the `geo` field written on create
- **Widget:**
  - the permission sheet states: granted, denied, denied forever, service
    off, pick an area
  - "For me" and "All" with their empty states
  - the new-match banner and the tab badge
  - the Donate countdown
  - the Radar markers, with the tile layer replaced in tests so there are
    no network calls
- **Rules emulator:**
  - `geo` is required and its shape is checked
  - `geo` is immutable
  - all Phase 2 rules still pass
- **Not testable here:** real GPS and map tiles on a phone. These are the
  owner's on-device checks.

## Builder's calls (owner may override)

- Radius options and default; distance band edges; 84-day interval.
- "Pick my area" uses the hospital list, not a map tap.
- The match count badge counts current matches, not unseen ones.
- Manual area stored only on the device.
