# BloodLink

A real-time blood request network that connects patients, verified donors,
hospitals and blood banks, starting with Rawalpindi and Islamabad.

A request reaches compatible, eligible donors nearby within seconds.
Donors see only an approximate distance, and contact details stay private
until a donor accepts.

Built with Flutter (Android first) and Firebase. It is also a COMSATS
CSC303 Mobile Application Development lab final.

## Status

| Phase | Scope | State |
|---|---|---|
| 0 | Foundations: project, Riverpod, go_router, Material 3 theme, font, lints, CI | Done |
| 1 | Onboarding and auth: splash, intro, email + Google sign-in, role, profile, rules v1 | Done |
| 2 | Requests core: tabs + Drawer, post/feed/detail with Hero, curated hospitals, rules v2 | Done |
| 3 | Location and matching: permission flow, area fallback, For me feed, distance bands, live OSM radar, rules v3 | Done |
| 4 | Responses and arrival: offers, confirm/decline, self-shared contacts, live trip status, auto-arrive, donation counting, Impact badges, rules v4 | Done |
| 5 | Device features: donor-card scan (camera + on-device ML Kit), shake to request, SQLite offline queue, donation history (DataTable) | Done |
| 6 | Admin moderation (DataTable), user reports, edit profile, live hospital list (Overpass API + SQLite cache), accessibility checks, rules v5 | Done |
| 7–8 | Notifications, launch | Planned |

## Requirements

- Flutter **3.50.3** stable (Dart 3.14.3)
- Android phone or emulator running **Android 7.0 (API 24) or newer**
- `android/app/google-services.json` from the Firebase console (project
  `bloodlink-8631f`). It is gitignored: download it from
  **Project settings → Your apps → Android** after cloning.
- For the security-rules tests only: Node 24.12+ and Java 25+.

## Run on your Android phone

1. Turn on **Developer options** and **USB debugging** on the phone, and
   connect it by USB.
2. From the project folder:

   ```bash
   flutter pub get
   ```

   ```bash
   flutter devices
   ```

   ```bash
   flutter run
   ```

To build an installable debug APK instead:

```bash
flutter build apk --debug
```

The APK is written to `build/app/outputs/flutter-apk/app-debug.apk`.

## Checks

```bash
flutter analyze
```

```bash
flutter test
```

Security rules, on the Firestore emulator (from `firestore/`):

```bash
npm ci
```

```bash
npm test
```

GitHub Actions runs format, analyze, Flutter tests and the rules tests on
every push (`.github/workflows/ci.yml`).

## Firestore security rules

`firestore/firestore.rules` is the master copy. Change it there, run the
rules tests, then publish it: Firebase console → **Firestore Database →
Rules** → paste the whole file → **Publish**.

What the rules allow today (v5):

- `users/{uid}` and `users/{uid}/private/contact`: only the owner.
- `requests/{id}`: readable by anyone who finished setup; created only by
  the requester together with `requestLocks/{uid}` (one open request per
  person); closed only by the requester. Never deleted, never
  self-verified, no contact details or free text. Each request carries its
  hospital's public location as `geo: {geohash, geopoint}`, which can't
  change after posting.
- `requests/{id}/responses/{donorUid}`: an offer, readable only by that
  donor and the requester. A donor can offer only on someone else's open,
  unexpired request, while available, outside the 84-day gap, with their
  own compatible blood group. Each step can only be taken by the right
  person (requester confirms, declines or marks donated; donor travels,
  arrives or cancels). Progress is a distance band and an ETA, never a
  position. Offers are never deleted and can't be re-made after a decline.
- `.../responses/{donorUid}/contacts/{uid}`: each side writes its own card,
  and the phone must equal that person's private number. Both cards are
  readable by the two of them only while the offer is confirmed, en route,
  arrived or donated; a cancel hides them again. Cards can't be edited.
- `users/{uid}` donation counts: a normal profile save can't change them.
  They go up by exactly one (critical count by one only for a critical
  request) in the same batch that marks a donated response as counted.
- Admin: a user whose `users/{uid}` document has `admin: true`. Only the
  project owner sets it, in the Firebase console; the app can neither set
  nor clear it. An admin may verify, flag (hide) or unflag any request,
  and close an open one as fulfilled or cancelled. Nothing else about a
  request changes.
- `reports/{requestId_uid}`: any user with a profile reports a request
  once, with a fixed reason and no free text. Only an admin reads and
  resolves them; reports are never deleted.
- Everything else: denied.

### Making yourself admin

1. Firebase console → **Firestore Database → Data → users →** your user
   document (its id is your UID: **Authentication → Users**).
2. **Add field**: name `admin`, type **boolean**, value **true**.
3. Reopen the app. **Admin** appears in the ☰ menu.

## Location and privacy

- Matching runs on each donor's phone: it compares open requests near the
  donor with their blood group, availability and last donation date.
- A donor's location (GPS, or a hospital picked as "my area") stays on the
  phone. Nothing about where a donor is gets written to Firestore.
- Other people see only distance bands (Under 2, 2–5, 5–10, 10–20 km).
- Medical values live in `lib/core/config/medical_config.dart` and are
  marked TODO(verify) until checked against official guidance.
- **Contact sharing (Phase 4):** a donor's number is saved when they offer
  but stays unreadable until the requester confirms them; confirming saves
  the requester's own number too. Only those two people can then read
  both, and only until either side cancels. Call and WhatsApp open the
  phone's own apps.
- **On the way:** the donor's phone shares a distance band and a rough ETA
  (distance ÷ 25 km/h), at most every 30 s, and marks "Arrived" within
  150 m of the hospital, only while the app is open.
- **Donor card scan (Phase 5):** the photo is read on the phone by ML Kit
  and deleted straight after; only the blood group you confirm is saved.
  The camera plugin's microphone permission is removed from the app.
- **On this phone only (SQLite `bloodlink.db`):** requests posted while
  offline, until they send, and your donation history.
- **Shake to request** is off by default (Settings). It only opens the
  form; nothing posts without your tap.
- Map tiles come from OpenStreetMap (© OpenStreetMap contributors), used
  lightly under its tile usage policy.

## Hospital data

`assets/data/hospitals.json` is a hand-picked list of 21 hospitals in
Rawalpindi and Islamabad. Coordinates come from OpenStreetMap
(© OpenStreetMap contributors, ODbL 1.0), looked up on 2026-12-20.

On top of it, the Hospitals screen fetches every named hospital in the
area from OpenStreetMap through the public Overpass API
(`overpass-api.de`), when opened with no copy or one over 30 days old, or
when the user taps refresh. The result is cached in SQLite; if the fetch
fails, the app keeps the saved or built-in list. Places only in
OpenStreetMap are added after the curated ones and are not checked by
BloodLink. The Overpass usage policy asks for light use and an
identifying User-Agent, both of which the app follows.

## Project layout

```
lib/
  main.dart                 Entry point: ProviderScope + BloodLinkApp
  app/                      App-wide wiring
    app.dart                MaterialApp.router, themes from providers
    router.dart             go_router config and route paths
    theme/                  Material 3 light/dark themes, theme mode state
  core/                     Code shared by features (widgets, utilities)
  features/<feature>/       One folder per feature
    presentation/           Screens and widgets
    domain/                 Models and business rules (added as needed)
    data/                   Repositories and data sources (added as needed)
assets/fonts/               Inter font (SIL Open Font License)
firestore/                  Security rules and their emulator tests
docs/superpowers/           Stack decisions and phase plans
```

## Tech stack

See `docs/superpowers/specs/2026-12-19-tech-stack-design.md` for every
package, its version and why it was chosen.

Note: from Flutter 3.47, Material widgets come from the
`material_ui` package (`package:material_ui/material_ui.dart`), not
`package:flutter/material.dart`, which is deprecated.

## Signing keys

`android/app/debug.keystore` is a shared **debug-only** key, committed on
purpose so every machine signs test builds the same way and one SHA-1 in
Firebase covers them all (Google sign-in needs it):

- SHA-1: `A5:5B:0B:AC:45:8D:D6:79:E5:20:D2:61:57:43:1A:FF:35:A7:D1:20`
- SHA-256: `EE:53:FE:6B:5A:12:D8:2C:25:33:C7:8B:46:A3:48:E0:3E:24:49:92:6C:8C:DC:F0:1C:82:A8:E9:76:3E:EA:5C`

It must never sign a Play Store release. Phase 8 adds a secret release key
that stays out of git.

## Secrets

Never commit `google-services.json`, `firebase_options.dart`, keystores,
`key.properties` or `.env` files. They are listed in `.gitignore`.
