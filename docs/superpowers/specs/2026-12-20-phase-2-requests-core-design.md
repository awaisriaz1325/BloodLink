# Phase 2 — Requests core: design

Date: 2026-12-20 · Status: approved (curated hospital list)

## Intent
A signed-in user posts an urgent blood request tied to a known hospital;
everyone signed in sees open requests live; the poster can close it. The app
gets its real navigation: four tabs and a Drawer.

## Goals / non-goals / anti-goals
- **Goals:** request form with validation; live feed (Cards + ListView);
  detail screen with Hero on the blood-group badge; owner can mark fulfilled
  or cancel; one open request per person enforced by rules; bottom tabs
  Radar / Requests / Donate / Impact; Drawer with Settings, Hospitals, Help,
  Sign out; rules v2 with emulator tests.
- **Non-goals:** matching, distance, map (Phase 3); responding / contact
  reveal (Phase 4); hospital staff verification and admin (Phase 6).
- **Anti-goals:** contact details or free text in a public request; a user
  marking their own request "verified"; a user posting many open requests.

## Approaches (hospital source)
| Option | Trade-off | Picked |
|---|---|---|
| Curated bundled list, coordinates looked up on OpenStreetMap (ODbL) | Real data, offline, fixed until Phase 6 | **Yes** (owner) |
| Free-text hospital | No verification, nothing for the Phase 3 map | No |

21 hospitals in `assets/data/hospitals.json`. Not found reliably on OSM and
left out for owner review: Federal Government Polyclinic, Cantonment General,
Rawalpindi Institute of Urology, AFIT, KRL, Sundas Foundation, Bahria
International, Federal General Hospital.

## Data
`requests/{id}`: `requesterUid, bloodGroup, units (1–10), hospitalId,
hospitalName, urgency (critical|high|normal), status
(open|fulfilled|cancelled|expired), verified (false on create), createdAt,
updatedAt, expiresAt (now < expiresAt ≤ now + 7 days)`.

`requestLocks/{uid}`: `requestId, createdAt`. Created in the same batch as
the request; removed in the same batch as closing it. Rules refuse a new
request while a lock exists → one open request per person, server-enforced,
no Cloud Functions.

Expiry: the feed hides requests past `expiresAt`. The owner's app closes
their own expired request (`status: expired`) before letting them post again.

## Rules v2 (additions)
- `requests`: read if signed in with a profile; create only as yourself,
  valid fields, `verified == false`, no existing lock, lock created in the
  same batch; update only by the owner, only `open → fulfilled|cancelled`
  (or `→ expired` once past `expiresAt`), only `status` and `updatedAt`,
  lock deleted in the same batch; no deletes.
- `requestLocks/{uid}`: owner read; create/delete only alongside the
  matching request change.

## Feed query
`where status == 'open'` only (no composite index to deploy); sort on the
phone by urgency then deadline; hide expired.

## Decisions made by Claude (owner can override)
- Any user with a profile may post, whatever role they picked.
- Default deadline by urgency: critical 6 h, high 24 h, normal 72 h; user
  can change it within 1 h to 7 days.
- Theme toggle moves from the home bar to Settings.
- Requests show no requester name.
