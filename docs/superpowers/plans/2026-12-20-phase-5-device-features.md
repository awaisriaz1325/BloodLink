# Phase 5 — Device features: plan

Spec: `docs/superpowers/specs/2026-12-20-phase-5-device-features-design.md`.
Native execution, TDD per task, commit per task.

- [ ] **Task 1 — Local database and offline queue.** `AppDatabase`
  (sqflite), `PendingRequestStore`, `DonationLogStore`, `NewRequest`
  JSON, `ConnectivityService`, `RequestPoster` (shared by the form and
  sync), `OutboxSync` + messages, form queues offline, feed "Waiting to
  send" card. Tests: store round trips (ffi), sync outcomes, offline post
  widget test.
- [ ] **Task 2 — Donation history.** Log on counting (TripHost), Impact
  DataTable. Tests: counting writes the log; table rows.
- [ ] **Task 3 — Shake to request.** `ShakeDetector`, `ShakeService`,
  setting + switch, `ShakeListener` in the shell, form `fromShake`
  prefill + banner. Tests: detector timing; shake opens the form only when
  enabled; prefill.
- [ ] **Task 4 — Donor card scan.** `parseBloodGroup`, `CardScanner`
  (ML Kit), `CardScanScreen` (camera), launcher provider, setup screen
  button + confirm dialog, manifest audio removal. Tests: parser table;
  scan fills the chips only after "Use it".
- [ ] **Task 5 — Ship.** Format, analyze, tests, rules tests (unchanged);
  version 0.6.0+6; README; APK checks (permissions, version); push; CI;
  send APK; report and ask before Phase 6.
