# Phase 1 — Onboarding and auth: design

Date: 2026-12-20 · Status: built

## Intent

A new user opens the app, sees a short intro once, signs in with email or
Google, says whether they want to donate, need blood or both, and fills a
profile. Their data is private to them from the first write.

## Goals / non-goals / anti-goals

- **Goals:** splash; 3-page intro shown once (SharedPreferences); email
  sign-in, sign-up and password reset; Google sign-in; role choice; profile
  form; Firestore rules v1 for `users/{uid}` tested in the emulator; theme
  choice persisted.
- **Non-goals:** email verification, phone OTP, account deletion, location,
  admin and staff tooling, bottom tabs (Phase 2).
- **Anti-goals:** a user able to make themselves staff or admin; another
  user able to read someone's phone number; a profile form that pretends to
  decide medical eligibility.

## Approaches (rules delivery)

| Option | Trade-off | Picked |
|---|---|---|
| Rules file in repo, tested in emulator here, owner pastes into console | Manual step per change; owner sees every change | **Yes** (owner's choice) |
| GitHub Actions deploys rules with a service-account secret | Automatic; powerful key stored in GitHub (High risk) | No |

## Design

### Flow and routing
`/splash` → (intro not seen) `/intro` → (signed out) `/sign-in` →
(no profile) `/setup/role` → `/setup/profile` → `/` (home).
One pure function decides redirects from a `SessionStatus`, so the rules of
the flow are unit-tested without widgets.

### Data (Firestore)
`users/{uid}`:
- `displayName` string 1–60
- `role` one of `donor`, `requester`, `both` (self-chosen intent only)
- `bloodGroup` one of `A+ A- B+ B- AB+ AB- O+ O-`, or null for requester-only
- `available` bool
- `lastDonationAt` timestamp or null, not in the future
- `createdAt`, `updatedAt` server timestamps

`users/{uid}/private/contact`: `phone` (`+92` followed by 10 digits),
`email`.

Staff and admin flags are **not** client-writable fields; Phase 6 adds them
through a path users cannot write.

### Rules v1
Deny by default. Owner may read, create and update their own `users/{uid}`
with field allow-list and validation; no deletes. Owner-only read/write on
`users/{uid}/private/contact`. Everything else denied.

### Code layout
- `lib/core/storage/local_settings.dart`: interface over SharedPreferences
  (onboarding seen, theme mode).
- `lib/features/auth/`: `AuthRepository` interface, Firebase implementation,
  `AppUser`, friendly error messages, sign-in and forgot-password UI.
- `lib/features/onboarding/`: splash and intro screens.
- `lib/features/profile/`: `UserProfile`, `BloodGroup`, `UserRole`,
  `ProfileRepository` interface, Firestore implementation, role and profile
  screens, validators.
- `firestore/`: `firestore.rules`, emulator config and rules tests (Node).

### Decisions made by Claude (owner can override)
- No email verification in the MVP.
- Phone required for every role, since contact reveal (Phase 4) needs it.
- Profile form shows blood group, last donation date and availability only
  when the role includes donating.
- Disclaimer on the profile form: "Final eligibility is decided by the blood
  bank."

## Left to the builder
Screen copy and layout details; error message wording.
