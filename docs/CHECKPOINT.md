# BloodLink checkpoint

Saved after Phase 6 (version 0.7.0+7). Resume here.

## State
- Branch: `awais/adoring-hamilton-pfch7d`. Phases 0–6 done; CI green on the last code commit.
- Firestore rules: v5 (`firestore/firestore.rules`). Publish it in the Firebase console before testing.
- Admin: set `admin: true` on your `users/{uid}` document in the console.

## Next direction (owner, semester project)
- Keep the app to the course lab manual (CSC303, Mobile Application Development). Explanations stay brief.
- Lab map to implement (from the manual's list of labs):
  - Labs 01–04: Dart basics, syntax, functions, OOP (plain Dart examples)
  - Labs 05–08: Flutter core widgets, layouts (Stack/Row/Column/Grid), stateful/stateless, ThemeData, TextStyles, custom widgets, cards, lists
  - Lab 09: midterm (exam, no build)
  - Labs 10–11: DataTable, SelectableText, Stack, multi-screen navigation, tabs, Hero animations
  - Lab 12: retrieving data from a server with Flutter APIs
  - Lab 13: Firebase, Firestore, Realtime Database, SharedPreferences
  - Lab 14: GPS tracking, Google Maps API, camera, mobile sensors
  - Lab 15: final exam (no build)
- Also in the manual: SQLite, dialogs and alerts, WebView, drawer, custom fonts, hot reload notes.

## Decisions (owner)
- No paid plan (Spark only). No Cloud Functions, so no Blaze work.
- Maps: keep OpenStreetMap (flutter_map). No Google Maps.
- No Realtime Database. Firestore only.

## Open items for production grade (later)
- Phase 7 without Blaze: background alerts are not possible (they need server-side sends). Account deletion would need a client-side flow and a rules change (Medium risk); not started.
- Phase 8 (release signing key, launch) is still pending; High risk, needs approval.
- Live Overpass hospital fetch is not yet verified from a phone.
- Medical values marked TODO(verify) still need official sources.
- The `docs/` plans are the reference for each feature.
