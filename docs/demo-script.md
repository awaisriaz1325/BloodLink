# BloodLink demo script

A walkthrough for a live demo with two Android phones (A and B), using the
real Firebase project. It creates all the demo data through the app, so
no admin keys are needed.

## Before the demo (once)

1. Publish the latest `firestore/firestore.rules` (Firebase console →
   Firestore Database → Rules → Publish).
2. Install the latest APK on both phones.
3. Phone A: sign up as **Ayesha**, role **I want to donate**, blood group
   **O−**, available, no recent donation. Allow location.
4. Phone B: sign up as **Bilal**, role **Both**, blood group **A+**.
5. Make Phone B's account an admin (README → "Making yourself admin").

## The story (about 8 minutes)

1. **Post (B):** Requests → **+** → A+, 2 units, Holy Family Hospital,
   Critical → Post. Show the card, then the detail screen (Hero animation).
2. **Match (A):** the banner "New A+ request …" appears. Open **Radar**:
   red pin at the hospital, grey hospital pins, your blue dot.
3. **Offer (A):** open the request → **I can help** (consent note).
4. **Confirm (B):** the offer card → **Confirm**. Both now see each
   other's number with **Call** and **WhatsApp**.
5. **Travel (A):** **On my way**. B sees the distance band and ETA, never
   A's position. **I'm here** (or auto-arrive near the hospital).
6. **Donated (B):** **Donation done**. A's **Impact** tab shows the count,
   lives helped and the first badge; the countdown restarts on **Donate**.
7. **Admin (B):** ☰ → **Admin**. Sort the table by urgency, filter
   **Open**, tap a row → **Mark verified**; the request shows the
   verified badge.
8. **Report (A):** on another of B's requests, tap the flag icon → pick a
   reason. B's **Reports (1)** tab lists it → **Resolve**.
9. **Device features:** Settings → Shake to request → shake (A).
   Airplane mode → post a request → "Waiting to send" → back online.
   Edit profile → **Scan donor card**.
10. **Hospitals:** ☰ → Hospitals → refresh, to load OpenStreetMap's list.

## Reset afterwards

Close open requests from the app (or as admin). Requests are kept for
history; there is no delete.
