# Phase 6 — Admin, live hospitals, polish: design

Date: 2026-12-20 · Status: approved by the owner ("Admin only, write the design and implement")

## Scope (owner decisions)

- **Admin is the only special role**, granted by the owner in the Firebase
  console. Per-hospital staff wait for server code (Phase 7).
- Also in: a **Report** button on requests and an **Edit profile** screen.

## 1. Admin

- Stored as `admin: true` on `users/{uid}`, separate from `role`, so an
  admin can still donate or request. The app reads it
  (`UserProfile.isAdmin`) but never writes it; rules v5 refuse creating a
  profile with it and changing it on save.
- ☰ menu shows **Admin** only for admins; `/admin` redirects anyone else
  home. The rules check again on every write (`isAdmin()` reads the
  caller's user document).
- **Moderation screen**: two tabs.
  - **Requests**: a `DataTable` of the 200 newest requests (single-field
    `orderBy createdAt`, so no composite index), sortable by group,
    hospital, urgency, status and deadline; filter chips All / Open /
    Unverified / Flagged (default Open). Tapping a row opens actions:
    verify or unverify, flag or unflag, and for open requests mark
    fulfilled or cancel.
  - **Reports (n)**: open reports with reason and request summary, and
    **Resolve**.
- **Flagged** requests (`flagged: true`) drop out of the feed and
  matching. They stay readable by id (a list query can't be limited by
  rules without a filter), which is acceptable for a demo.
- An admin may change only `verified`, `flagged`, `status` (open →
  fulfilled/cancelled) and `updatedAt`.
- **Owner's lock after an admin close**: the lock then points at a closed
  request. `RequestPoster` now treats that like a missing request and
  clears the lock before posting (the v2 rule already lets the owner do
  this).

## 2. Reports

- `reports/{requestId}_{uid}`: `requestId, reporterUid, reason, status,
  createdAt`. Reasons are a fixed list (fake, wrong details, money or
  private contact, other), with no free text. One per person per request;
  a second attempt fails and the app says "You may have reported this
  request already."
- Shown as a flag icon in the request's app bar, never on your own request.

## 3. Edit profile

- ☰ → **Edit profile** reuses the setup form, prefilled (name, phone from
  the private document, blood group, last donation, availability). Saving
  keeps the role, counts and admin flag, then returns with "Profile
  saved." Card scan is available here too. Changing role is not offered
  yet.

## 4. Live hospital list (REST API)

- `OverpassHospitalApi` (`http`): one POST to
  `https://overpass-api.de/api/interpreter` asking for named
  `amenity=hospital` nodes, ways and relations in 33.45,72.85–33.80,73.25,
  with a BloodLink User-Agent and a 40 s timeout. `name:en` is preferred.
- `HospitalCatalog.withLive` keeps the curated 21 and appends places it
  lacks (matched by OSM element, then by name). A place without
  `addr:city` takes the city of the nearest curated hospital.
- Cached in SQLite (database v2 adds `hospital_cache`, migrated in
  `onUpgrade`). Fetched when the Hospitals screen opens with no cache or
  one over 30 days old, or on refresh. A failure keeps the lists and shows
  a message. Loading shows a progress bar; the screen states where its
  data came from.
- Terms: ODbL attribution shown; Overpass asks for light use and an
  identifying User-Agent.

## 5. Accessibility

- Widget tests run Flutter's `androidTapTargetGuideline`,
  `labeledTapTargetGuideline` and `textContrastGuideline` on ten screens
  in light and dark themes, in a tall window so whole screens are
  checked. Headers and the hospital status line carry semantics.

## 6. Demo data

- Seeding production needs a service-account key, which we never take
  (High risk). Instead `docs/demo-script.md` walks through creating the
  demo data with two phones in a few minutes.

## Rules v5 summary

`isAdmin()`, `sameAdmin()`, admin request update, `reports/{id}`; profile
create refuses `admin`. Emulator tests: `firestore/test/admin.test.js`.
