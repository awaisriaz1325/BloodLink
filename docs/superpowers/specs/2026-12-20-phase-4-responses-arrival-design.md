# Phase 4 — Responses and arrival: design

Date: 2026-12-20 · Status: approved by the owner (2026-12-20), implemented

## Intent

Make the spec's demo step real on the free Spark plan: "Phone A accepts;
both phones now show contact details and the live radar map". Then carry it
through to a confirmed donation, which shows up on the donor's Impact tab.
No one's number or position may leak along the way.

## Goals

- A donor offers to help with a request ("I can help"), or hides it on
  their phone ("Not for me").
- The requester sees offers and can **Confirm** or **Decline** each one.
- Phone numbers are revealed to exactly those two people, only after both
  agree.
- The donor's trip: **On my way**, then a live distance band and a rough
  ETA for the requester, then **Arrived** (automatic within 150 m of the
  hospital, or a manual **I'm here**).
- The requester marks **Donation done**. The donor's count goes up once and
  their last-donation date resets, which restarts the eligibility countdown.
- The Impact tab shows donations, lives helped and badges.
- Either side can cancel at any step.

## Non-goals (later phases)

- Staff and admin confirming donations, and staff verifying requests:
  Phase 6.
- Push alerts while the app is closed, and server-checked counters: Phase 7
  (Blaze).
- Road routing or traffic-aware ETA, which needs a paid or rate-limited
  routing service.

## Anti-goals

- A phone number readable by anyone except the two confirmed people, or
  still readable after a cancel.
- A donor's coordinates readable by anyone else, at any step.
- A donor able to inflate their own donation count.
- A donor able to claim a blood group or eligibility that differs from
  their profile.

## Approaches

| Approach | Trade-off | Decision |
|---|---|---|
| **Self-share after mutual consent.** Each person writes their own number, copied from their private profile, into a doc that only the two of them can read, and only while the match is active. | Free. Rules check the number equals the writer's private contact. Trusts each phone to run the app's flow, which rules tests pin down. | **Chosen by the owner** |
| Cloud Function reveal | The spec's trusted path. Needs Blaze and a card (Medium risk); pulls Phase 7 forward. | Rejected for now |

Builder's call, following the spec's privacy rule 1: en-route progress is
shared as a **distance band and an ETA, never coordinates**. On the
requester's map the donor appears as a ring around the hospital.

## Data model

### `requests/{rid}/responses/{donorUid}`

The document id is the donor's uid, so each donor has one response per
request.

| Field | Type | Notes |
|---|---|---|
| `donorUid` | string | Equals the document id |
| `donorName` | string, 1–30 | The donor's first name, from their profile |
| `bloodGroup` | string | Must equal the donor's profile blood group and be able to give to the request |
| `offerBand` | band string | The distance band when the donor offered |
| `status` | `offered`, `confirmed`, `declined`, `en_route`, `arrived`, `donated`, `cancelled` | |
| `liveBand` | band string or null | Only while `en_route` |
| `etaMinutes` | int 0–600 or null | Only while `en_route` |
| `cancelledBy` | `donor`, `requester` or null | |
| `counted` | bool | Becomes true once the donor's count went up |
| `createdAt`, `updatedAt` | server time | |

The band strings are `under2`, `from2to5`, `from5to10`, `from10to20` and
`over20`, matching the `DistanceBand` names.

### `requests/{rid}/responses/{donorUid}/contacts/{uid}`

- `uid` is the donor or the requester. The doc holds `{name, phone}`.
- `phone` must equal the writer's `users/{uid}/private/contact.phone`.
- **Donor:** writes their contact when offering, in the same batch. It is
  readable only once the requester confirms.
- **Requester:** writes their contact in the same batch as **Confirm**.
- **Readable** by the donor and the requester only while the response is
  `confirmed`, `en_route`, `arrived` or `donated`. A cancel or decline cuts
  access immediately.

### Profile additions on `users/{uid}`

- `donationCount` (int, default 0) and `criticalCount` (int, default 0),
  where `criticalCount` counts donations to critical requests.
- `lastCountedRequestId` (string or null), the audit link for the last
  increase.

## Status machine (enforced by rules)

| From | To | Who | Extra |
|---|---|---|---|
| (none) | `offered` | donor | The request is open and live, and isn't theirs. The donor has a profile, is available and eligible (84 days), their blood group matches the profile and is compatible, and their contact is written in the same batch. |
| `offered` | `confirmed` | requester | The requester's contact is written in the same batch |
| `offered` | `declined` | requester | |
| `confirmed` | `en_route` or `arrived` | donor | |
| `en_route` | `arrived` | donor | |
| `en_route` | `en_route` | donor | Only `liveBand`, `etaMinutes` and `updatedAt` change |
| `confirmed`, `en_route` or `arrived` | `donated` | requester | |
| `offered`, `confirmed`, `en_route` or `arrived` | `cancelled` | either | `cancelledBy` is set to the canceller's side |
| `donated`, with `counted` false | the same, with `counted` true | donor | In one batch with their profile: `donationCount` +1, `criticalCount` +1 if the request is critical, `lastDonationAt` set to the request time and `lastCountedRequestId` set to `rid`. Each write checks the other with `getAfter`. |

- On every update, `updatedAt` equals the request time, and identity fields
  (`donorUid`, `donorName`, `bloodGroup`, `offerBand`) never change.
- **Reading responses:**
  - The donor can read their own.
  - The request's requester can read all responses to that request, as a
    list query on the subcollection.
- There are no collection-group queries, because those would need an index
  created in the console. The donor's phone keeps a local list of the
  request ids it offered on, and reads each response by its path.

## Screens

- **Request detail (donor view, live request):**
  - **I can help**, with the note "Your number is shared only if the
    requester confirms you".
  - **Not for me**, which hides the request from "For me" on this phone.
  - After offering, the status card shows, as it applies: waiting for
    confirmation; confirmed, with the requester's name and number plus
    **Call** and **WhatsApp**; **On my way**; **I'm here**; **Cancel**.
- **Request detail (requester view):**
  - An "Offers" section shows each offer as name · blood group · band, with
    **Confirm** and **Decline**.
  - Once confirmed, it shows the donor's number with **Call** and
    **WhatsApp**, and the live status: "~2–5 km away · about 8 min", then
    "Arrived".
  - **Donation done** and **Cancel**.
  - A units line, "2 of 3 units covered", counting responses that are
    confirmed, en route, arrived or donated.
- **Trip tracking** (donor's phone, while `en_route` with the app open):
  - Uses the precise position stream (high accuracy, 25 m filter).
  - Writes `liveBand` and `etaMinutes` only when either changes, at most
    every 30 s.
  - Within 150 m of the hospital, it sets `arrived` automatically.
- **ETA:** distance ÷ 25 km/h city speed, rounded up and shown as
  "about N min". This is an estimate, not a route.
- **Active trip banner** on the donor's Requests tab: "Your trip to PIMS ·
  On my way". Tapping it opens the request.
- **Radar:**
  - **Requester:** their open request's hospital is highlighted, and each
    en-route donor is a ring around it, sized to the donor's band.
  - **Donor on a trip:** the destination hospital is highlighted.
- **Impact tab:**
  - "N donations" and "Up to 3N lives helped".
  - Badges: First donation (1), Regular (3), Hero (5), Champion (10), and
    Critical responder (`criticalCount` ≥ 1).
  - The disclaimer.
- **Counting:** the donor's phone sees `donated` with `counted` false and
  runs the counting batch once.

## Medical and config values (`medical_config.dart` / matching config)

- `livesPerDonation = 3`. TODO(verify): this is a common public figure,
  "up to 3 lives", not yet from an official source. Shown as "up to".
- `arrivalRadiusMeters = 150`, `citySpeedKmh = 25`,
  `progressWriteInterval = 30 s`.

## Constraints

- Free Spark plan. No new Firestore index and no Functions. Rules v4 is
  pasted by the owner.
- New package: url_launcher ^6.3.3 (pub.dev, 2026-12-20), for `tel:` and
  `https://wa.me/<digits>`.
- **Android 11+ package visibility:** `<queries>` entries for the `tel`
  and `https` intents in the manifest. TODO(verify) against url_launcher's
  README when adding it.
- The donor's live location still never goes to Firestore. Only the band
  and ETA do.

## Testing

- **Unit:**
  - status transitions (who may do what)
  - ETA rounding
  - badge thresholds and lives
  - the band-change throttling
  - the arrival check at 149 m and 151 m
- **Repository** (fake_cloud_firestore):
  - each method writes exactly the documented fields
  - offer and confirm batches include the contact doc
  - counting updates both docs
- **Rules emulator** (the bulk of this phase):
  - **Offering:** valid offer; offering on your own, a closed or a lapsed
    request; offering while unavailable or ineligible; a blood group that
    differs from your profile or is incompatible; an offer without the
    contact; a contact phone that differs from your private phone.
  - **Contacts:** contacts unreadable to a third person, and unreadable to
    either side before confirm and after cancel or decline.
  - **Transitions:** only the right side can make each move; identity
    fields stay fixed; en-route updates are limited to band and ETA.
  - **Counting:** it works once; a second time is refused; it is refused
    without a donated response; profile edits can't change counts.
- **Widget:**
  - the donor flow: offer, waiting, confirmed with contact, on my way, I'm
    here, cancel
  - the requester flow: offers, confirm, contact, live band and ETA,
    donation done
  - "Not for me" hides a request
  - the Impact tab
  - the trip banner
  - the auto-arrive using the fake location stream
- **Not testable here:** real calls or WhatsApp, real GPS movement, and two
  real phones. These are the owner's on-device checks.

## Builder's calls (owner may override)

- Bands and ETA instead of live coordinates.
- The requester confirms the donation until staff exist.
- 150 m arrival radius; 25 km/h ETA speed; 30 s write throttle.
- Badge names and thresholds; "up to 3 lives" per donation.
- No re-offer after a cancel or decline on the same request.
- "Not for me" is stored only on the phone.
- The offer list is kept on the phone (lost on reinstall). Phase 7 can move
  it server-side.
