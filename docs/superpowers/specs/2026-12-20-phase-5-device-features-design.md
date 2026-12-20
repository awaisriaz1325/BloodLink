# Phase 5 — Device features: design

Date: 2026-12-20 · Status: approved by the owner ("write the design and implement")

## Intent

Use the phone itself: the camera reads a donor card, a shake starts an urgent
request, and a request posted with no signal waits safely on the phone and
sends itself later. Every value read or guessed is confirmed by the user
before anything is saved or posted.

## Scope (owner decisions)

- Offline queue holds **only new requests** (not offers or status taps).
- Shake to request is **off by default**, and always lands on the form.

## Features

### 1. Donor card scan (Camera + on-device ML)
- Profile setup has **Scan donor card** next to the blood-group chips.
- A live camera preview (`camera`, back lens, no audio) with **Take photo**.
- The photo goes to ML Kit text recognition (Latin, on-device), then the
  temporary file is deleted. The image never leaves the phone.
- `parseBloodGroup(text)` finds the group. It accepts `O+`, `O +ve`,
  `B Positive`, `AB Neg`, `A Rh+`, `0+` (OCR reads O as zero), `−`/`–`.
  - A group on a line that mentions blood/group wins.
  - Otherwise exactly one distinct group must appear; two different
    groups and no label means "not sure", returning null.
- A dialog asks "We read O-. Use it?". Only **Use it** fills the chips.
- Camera denied shows "Camera access is off" with Open settings.
- The microphone permission that the camera plugin adds is removed in our
  manifest (`tools:node="remove"`): we never record video.

### 2. Shake to request (sensor)
- Settings: **Shake to request** switch, off by default (SharedPreferences
  `shake_to_request`).
- `userAccelerometerEventStream` (gravity removed). `ShakeDetector`: a peak
  above 15 m/s², then a second peak 250 ms–1 s later, counts as a shake; then
  3 s of quiet. TODO(verify): tune the threshold on real phones.
- A shake (signed in, not already on the form) opens
  `/requests/new?from=shake`: urgency Critical, hospital = "my area" if set,
  a banner "Started by a shake. Check the details, then post." A light
  haptic. **Nothing is posted without the Post button.**

### 3. Offline queue (SQLite)
- `bloodlink.db` (sqflite), table `pending_requests(id INTEGER PRIMARY KEY
  AUTOINCREMENT, payload TEXT, created_at INTEGER)`; payload is the
  `NewRequest` as JSON.
- Posting while offline (`connectivity_plus` reports none) saves to the
  queue, returns to the feed, and shows "Saved on this phone. It will be
  sent when you're back online." The feed shows a **Waiting to send** card
  with a Delete button.
- Only one waiting request at a time (mirrors one open request per person).
- Sync runs at app start and whenever connectivity comes back:
  - deadline less than 15 minutes away (or past) → dropped: "Your request for PIMS
    expired before it could be sent."
  - already an open request → dropped: "…not sent: you already have an
    open request."
  - otherwise posted with the same checks as the form, then removed. A
    failure keeps it for the next try.
- Connectivity says "a network", not "the internet": a request on a dead
  Wi-Fi is posted normally and Firestore sends it once it can (Firestore's
  own offline write cache). The feed already reads from Firestore's
  offline cache.

### 4. Eligibility and donation history (SQLite)
- The countdown already ships (Phase 3). Phase 5 adds table
  `donations(request_id TEXT PRIMARY KEY, hospital TEXT, donated_at
  INTEGER, critical INTEGER)`, written on this phone when a donation is
  counted.
- Impact tab: **Donation history** as a DataTable (Date, Hospital,
  Critical), noted "Recorded on this phone".

## New packages (checked on pub.dev 2026-12-20)
camera ^0.12.2, google_mlkit_text_recognition ^1.0.3, sensors_plus ^7.1.1,
sqflite ^2.4.8, path, connectivity_plus ^7.3.1 (7.3.2 needs a newer Linux
dbus than geolocator allows; Android is unaffected), dev:
sqflite_common_ffi ^2.4.8 (SQLite in unit tests).

## Testing
- Unit: `parseBloodGroup` table, `ShakeDetector` timing, outbox sync
  outcomes, SQLite stores on an in-memory ffi database, NewRequest JSON
  round trip.
- Widget: scan → confirm fills the group; scan cancelled/none found;
  shake opens a pre-filled form (only when enabled); offline post queues
  and shows Waiting to send; Impact history table.
- Not testable here: real camera, ML Kit accuracy, real shakes,
  airplane-mode sync. Those need the phone.

## Risks
- OCR misreads (Medium): always a confirm dialog; never saves silently.
- Accidental shake (Low): off by default; form only.
- APK grows by the ML Kit model (Low).
