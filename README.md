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
| 3 | Matching and radar map | Next |
| 4–8 | Responses, device features, admin, launch | Planned |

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

What the rules allow today (v2):

- `users/{uid}` and `users/{uid}/private/contact`: only the owner.
- `requests/{id}`: readable by anyone who finished setup; created only by
  the requester together with `requestLocks/{uid}` (one open request per
  person); closed only by the requester. Never deleted, never
  self-verified, no contact details or free text.
- Everything else: denied.

## Hospital data

`assets/data/hospitals.json` is a hand-picked list of 21 hospitals in
Rawalpindi and Islamabad. Coordinates come from OpenStreetMap
(© OpenStreetMap contributors, ODbL 1.0), looked up on 2026-12-20. Phase 6
adds a live source on top of it.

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
