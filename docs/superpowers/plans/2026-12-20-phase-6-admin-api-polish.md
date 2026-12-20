# Phase 6 Implementation Plan

**Goal:** admin moderation, reports, edit profile, live hospital list, accessibility checks.
**Spec:** docs/superpowers/specs/2026-12-20-phase-6-admin-api-polish-design.md

### Task 1: Rules v5 (test-first)
- `firestore/test/admin.test.js`: admin flag can't be self-set; admin verify/flag/close only; owner frees the lock after an admin close; reports once, honest, admin-only read and resolve.
- Mutation-check `sameAdmin`, the admin status clause and the report id check.

### Task 2: Models
- `UserProfile.isAdmin` (read from `admin`), `BloodRequest.flagged` + `copyWith`; feed and matcher skip flagged; `RequestPoster` clears a lock whose request is closed.

### Task 3: Admin repository, screen, Report, Edit profile
- `AdminRepository` (`watchRecentRequests`, `moderate`, `watchOpenReports`, `resolveReport`, `report`), Firestore implementation and fake.
- `AdminScreen` (DataTable, sort, filter chips, row actions, reports tab); drawer entries; `/admin` guard; `/profile/edit`.

### Task 4: Live hospitals
- `OverpassHospitalApi`, `HospitalCatalog.withLive`, `SqliteHospitalCache` (DB v2 + upgrade test), `HospitalSync`, Hospitals screen states.

### Task 5: Accessibility, docs, release
- Guideline tests, tall window, mutation-checked. README, demo script, version 0.7.0+7, APK, CI.
