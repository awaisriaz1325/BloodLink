# BloodLink: tools and technologies (finalised)

Date: 2026-12-19 · Status: approved 2026-12-19

## Intent

Lock the toolchain before Phase 0 so the CSC303 lab final and the later
launch build share one codebase. Every choice must (a) cover a graded course
topic clearly, (b) be explainable in a viva, and (c) carry forward to the
launch phase without a rewrite.

## Goals, non-goals, anti-goals

- **Goals:** stable, current packages; free to run for the lab final; each
  graded topic visible in the code; testable without a live Firebase.
- **Non-goals (for now):** Cloud Functions, FCM push, Crashlytics, iOS.
- **Anti-goals:** anything that needs a paid plan or API key for the demo;
  code generation that hides logic the student must explain; discontinued
  packages.

## Constraints

- Android first. Measured from the Phase 0 build: min SDK 24 (Flutter's
  default), target and compile SDK 36. Re-check when Firebase is added.
- Firebase project supplied by the owner before Phase 1. Phase 0 does not
  need it.
- `google-services.json` and any keys stay out of git.
- Free Spark plan for phases 0 to 6. Blaze only in Phase 7, after asking.

## Decided stack

Versions checked on pub.dev and the Flutter release feed on 2026-12-19.

| Area | Choice | Version |
|---|---|---|
| SDK | Flutter stable / Dart | 3.50.3 / 3.14.3 |
| Material widgets | material_ui (flutter.dev; replaces the deprecated `package:flutter/material.dart` since Flutter 3.47) | ^1.14.0 |
| State | flutter_riverpod (no code generation) | ^3.5.0 |
| Routing | go_router | ^18.2.1 |
| Firebase | firebase_core / firebase_auth / cloud_firestore | ^5.3.0 / ^7.2.0 / ^7.3.0 |
| Google sign-in | google_sign_in (v7 API) | ^7.2.0 |
| Local storage | sqflite / shared_preferences | ^2.4.8 / ^2.5.6 |
| Location | geolocator | ^14.2.0 |
| Geohash + radius query | geoflutterfire_plus | ^0.2.0 |
| Map | flutter_map + latlong2 (OpenStreetMap tiles) | ^8.4.0 / ^0.10.1 |
| Camera | camera (live preview) | ^0.12.2 |
| Text recognition | google_mlkit_text_recognition | ^1.0.3 |
| Sensor | sensors_plus | ^7.1.1 |
| REST | http | ^1.7.0 |
| Connectivity (offline queue) | connectivity_plus | ^7.3.2 |
| Local notifications | flutter_local_notifications | ^23.2.0 |
| Permissions | permission_handler | ^13.1.1 |
| Font | Bundled .ttf asset (Inter, OFL licence) | n/a |
| Lints | flutter_lints | ^6.0.0 |
| Tests | flutter_test, mocktail, fake_cloud_firestore, firebase_auth_mocks | sdk / ^1.0.5 / ^4.5.0 / ^0.16.0 |
| Rules tests | Firebase emulator + Node rules-testing library | TODO(verify) in Phase 2 |
| CI | GitHub Actions: `flutter analyze` + `flutter test` | n/a |

Package name: `com.awais.bloodlink` (proposed; owner may change it before
Phase 1).

## Approaches considered

| Decision | Picked | Alternative | Why |
|---|---|---|---|
| Riverpod style | Plain providers | riverpod_generator + freezed | Fewer build steps; every line is visible for the viva. Can add codegen later. |
| Geofence "Arrived" | geolocator stream + distance check while app is open | native_geofence (background) | Reliable for a live demo, easy to unit test. `geofence_service` is discontinued. native_geofence moves to launch phase. |
| Geohash | geoflutterfire_plus | dart_geohash + hand-written queries | Maintained (Dec 2026) and does Firestore radius queries directly. |
| Map | flutter_map + OSM | google_maps_flutter | No API key or billing. Google Maps stays an option. |
| Camera | camera | image_picker | Live preview shows the Camera topic clearly. |
| Font | Bundled asset | google_fonts | Works offline; clearly demonstrates custom fonts. |
| Lints | flutter_lints | very_good_analysis | Standard for coursework; stricter set can come later. |
| Server logic | In-app behind a feature flag (MVP) | Cloud Functions now | Keeps the lab final on the free plan. Moves to Functions in Phase 7. |

## Where things run

- `flutter analyze` and `flutter test` run in the cloud session (Flutter
  installed there in Phase 0) and in GitHub Actions.
- Running on the phone happens on the owner's own computer.

## Open items (not blocking Phase 0)

- Firebase project ID and `google-services.json`: owner provides before
  Phase 1.
- Owner's phone Android version and local Flutter install: confirm before
  the first on-device run.
- OpenStreetMap tile and Overpass/Nominatim usage terms: check in Phase 6.
- Each package's Android setup steps: read from its README at install time.
