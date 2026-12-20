# Phase 1 — Onboarding and Auth Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Splash → intro (once) → email/Google sign-in → role → profile →
home, with profiles stored privately in Firestore under tested rules.

**Architecture:** Repositories behind interfaces (`AuthRepository`,
`ProfileRepository`, `LocalSettings`) exposed as Riverpod providers and
overridden with fakes in tests. A pure `redirectFor(SessionStatus, location)`
function drives go_router.

**Tech Stack:** firebase_core ^5.3.0, firebase_auth ^7.2.0, cloud_firestore
^7.3.0, google_sign_in ^7.2.0, shared_preferences ^2.5.6; tests:
fake_cloud_firestore, firebase_auth_mocks, mocktail; rules: firebase-tools
16.0.1 + @firebase/rules-unit-testing 6.0.0.

**Spec:** `docs/superpowers/specs/2026-12-20-phase-1-onboarding-auth-design.md`

## Global Constraints

- Android reads Firebase config from `android/app/google-services.json`
  through the `com.google.gms.google-services` Gradle plugin 4.6.0; no
  `firebase_options.dart`.
- `GoogleSignIn.instance.initialize()` without client IDs (web client comes
  from google-services.json).
- Roles a user can pick: `donor`, `requester`, `both`. Never staff/admin.
- Blood groups: `A+ A- B+ B- AB+ AB- O+ O-`.
- Phone stored as `+92` + 10 digits, only in `users/{uid}/private/contact`.
- Disclaimer copy: "Final eligibility is decided by the blood bank."

## Review Focus

1. User closes the app during setup: on reopen they land on the unfinished
   setup step, not home (redirect test).
2. User cancels the Google account picker: no error banner, stays on sign-in
   (repository returns null; widget test).
3. Phone typed as `0300 1234567`, `03001234567` or `+92 300 1234567`: all
   normalise to `+923001234567`; `12345` is rejected (validator test).
4. Last donation date in the future: rejected in the form and by rules.
5. A user writing `role: 'admin'` or another user's document: denied (rules
   tests).

---

### Task 1: Firebase wiring and local settings
- Gradle: add google-services plugin 4.6.0 (settings + app).
- `lib/core/storage/local_settings.dart`: `abstract interface class LocalSettings { bool get onboardingSeen; Future<void> markOnboardingSeen(); ThemeMode get themeMode; Future<void> setThemeMode(ThemeMode mode); }`, `SharedPrefsLocalSettings` over `SharedPreferencesWithCache`, `localSettingsProvider` (overridden in `main`).
- `ThemeModeController` reads/writes through `LocalSettings`.
- `main.dart`: `Firebase.initializeApp()`, `GoogleSignIn.instance.initialize()`, create settings, `runApp`.
- Tests: settings round-trip with `InMemorySharedPreferencesAsync`; theme mode persisted.

### Task 2: Profile domain and validators
- `BloodGroup` enum with `label` and `fromLabel`; `UserRole` enum (`donor`, `requester`, `both`) with `includesDonor`.
- `UserProfile` (`uid, displayName, role, bloodGroup?, available, lastDonationAt?`) with `toFirestore()` / `fromFirestore()`.
- `ProfileValidators`: `name`, `phone`, `normalisePhone`, `lastDonation`.
- Tests: Review Focus 3 and 4; map round-trip.

### Task 3: Repositories
- `AuthRepository`: `Stream<AppUser?> authStateChanges()`, `AppUser? get currentUser`, `signInWithEmail`, `signUpWithEmail`, `sendPasswordReset`, `Future<AppUser?> signInWithGoogle()` (null on cancel), `signOut`. `AuthFailure` with friendly message from Firebase codes.
- `ProfileRepository`: `Stream<UserProfile?> watchProfile(String uid)`, `Future<void> saveProfile(UserProfile, {required String phone, required String email})` (batch: profile + private contact, server timestamps).
- Tests with firebase_auth_mocks and fake_cloud_firestore.

### Task 4: Session and router
- `SessionStatus` sealed: `loading`, `needsOnboarding`, `signedOut`, `needsSetup`, `ready`.
- `sessionStatusProvider` combines settings + auth stream + profile stream.
- `String? redirectFor(SessionStatus status, String location)`; router uses `refreshListenable`.
- Tests: table of status × location → expected redirect (Review Focus 1).

### Task 5: Screens
- Splash, Intro (3 pages, Skip/Next/Get started), Sign-in (email/password, create-account toggle, forgot password, Google), Role, Profile form, Home gets a sign-out action.
- Widget tests with fake repositories: intro marks seen; sign-in validation; Google cancel shows no error (Review Focus 2); role → profile; profile hides donor fields for requester-only; saving calls repository.

### Task 6: Rules and emulator tests
- `firestore/firestore.rules`, `firebase.json`, `firestore/package.json`, `firestore/test/rules.test.mjs` (Node test runner).
- Tests: owner create/read/update OK; other user denied; `role: 'admin'` denied; unknown field denied; future `lastDonationAt` denied; private contact owner-only; any other collection denied (Review Focus 5).
- CI job `rules` runs emulator tests.

### Task 7: Verify and ship
- `dart format`, `flutter analyze`, `flutter test`, rules tests, `flutter build apk --release --target-platform android-arm64`; commit, push, CI green; send APK; give paste-the-rules steps.
