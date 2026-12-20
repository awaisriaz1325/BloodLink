# Phase 2 — Requests Core Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Post, browse and close blood requests; app gets tabs and a Drawer.

**Architecture:** `features/hospitals` (asset repository), `features/requests`
(domain, Firestore repository, feed/detail/form), `app/shell` (tabs and
Drawer via `StatefulShellRoute.indexedStack`). Time comes from a
`clockProvider` so expiry is testable.

**Tech Stack:** existing; no new packages.

**Spec:** `docs/superpowers/specs/2026-12-20-phase-2-requests-core-design.md`

## Global Constraints
- Units 1–10; deadline 1 h to 7 days ahead; defaults 6 h / 24 h / 72 h.
- `verified` is always false from the app.
- Requests carry no contact details and no free text.
- Hero tag: `request-badge-<requestId>`.
- OSM attribution "© OpenStreetMap contributors" wherever hospitals are listed.

## Review Focus
1. Request passes its deadline while the feed is open: it disappears without
   a restart (clock-driven test).
2. User with an expired open request tries to post again: old one is closed
   as expired, new one allowed (repository + rules tests).
3. Second open request while one is active: blocked in UI, refused by rules.
4. Someone edits another person's request or sets `verified: true`: refused.
5. Feed with zero requests or a load error: clear empty / error state.

---

### Task 1: Hospitals
- `Hospital`, `HospitalRepository.loadAll()`, `AssetHospitalRepository`, `hospitalsProvider`.
- Tests: 21 hospitals, unique ids, all inside the twin-city box, attribution present.

### Task 2: Request domain
- `Urgency` (rank, defaultDeadline), `RequestStatus`, `BloodRequest` (`isExpiredAt(now)`), `NewRequest`, `sortForFeed`.
- Tests: defaults, expiry, ordering.

### Task 3: Request repository
- `watchOpenRequests()`, `watchRequest(id)`, `watchMyLock(uid)`, `create(NewRequest) → id`, `close(request, status)`.
- Tests (fake_cloud_firestore): request + lock written together; close removes lock; expired closes as `expired`.

### Task 4: Shell, tabs, Drawer, settings, hospitals, help, donate tab
- Routes: `/requests`, `/requests/new`, `/requests/:id`, `/radar`, `/donate`, `/impact`, `/settings`, `/hospitals`, `/help`.
- Donate tab availability switch via `ProfileRepository.setAvailability`.
- Widget tests for tab switching, Drawer items, theme in Settings.

### Task 5: Feed, detail, form
- Feed with empty/error states; detail with owner actions; form with lock check.
- Widget tests incl. Review Focus 1, 3, 5.

### Task 6: Rules v2 + tests; verify; ship
- Rules tests incl. Review Focus 2–4; full verification; APK; push; CI.
