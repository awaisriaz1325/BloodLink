# Phase 0 — Foundations Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** An Android Flutter app skeleton that boots to a placeholder home
screen, with Riverpod, go_router, a Material 3 light/dark theme using a
bundled font, lint rules, tests, a README and CI.

**Architecture:** Feature-first folders (`lib/features/<feature>/{presentation,domain,data}`)
plus `lib/app/` for app-wide wiring (router, theme) and `lib/core/` for
shared code. Riverpod providers own the router and theme mode so widgets
never build them directly.

**Tech Stack:** Flutter 3.50.3 / Dart 3.14.3, flutter_riverpod ^3.5.0,
go_router ^18.2.1, flutter_lints ^6.0.0, Inter font (OFL).

**Spec:** `docs/superpowers/specs/2026-12-19-tech-stack-design.md`

## Global Constraints

- Android only: `flutter create --platforms android`.
- Application ID `com.awais.bloodlink` (org `com.awais`, project `bloodlink`).
- No code generation (plain Riverpod providers).
- Only add packages a phase actually uses; Phase 0 adds flutter_riverpod and go_router.
- `google-services.json`, `firebase_options.dart`, keystores and `key.properties` are gitignored.
- Font is a bundled asset (`assets/fonts/`), with its licence file committed beside it.

## Review Focus

1. Dark mode: every screen must read correctly when the phone is in dark mode
   (theme test asserts both brightnesses exist and use Material 3).
2. Font missing from the bundle silently falls back to Roboto: test asserts the
   theme's font family is `Inter` and the pubspec declares it.
3. Unknown route (e.g. a stale deep link): router must show an error screen,
   not crash (router test).
4. CI and local Flutter drift: CI pins Flutter 3.50.3.
5. A secret file committed by accident: `.gitignore` entries checked by a
   grep in the verification task.

---

### Task 1: Project scaffold, lints, font asset

**Files:**
- Create: Flutter project at repo root (`flutter create --org com.awais --project-name bloodlink --platforms android .`)
- Create: `assets/fonts/Inter-{Regular,Medium,SemiBold,Bold}.ttf`, `assets/fonts/OFL.txt`
- Modify: `pubspec.yaml` (deps, font family `Inter` weights 400/500/600/700), `analysis_options.yaml`, `.gitignore`

- [x] Scaffold; delete the counter sample and its test.
- [x] Add flutter_riverpod ^3.5.0 and go_router ^18.2.1; keep flutter_lints ^6.0.0.
- [x] Download Inter from its official release; copy four static TTFs and the licence.
- [x] `flutter pub get` succeeds.

### Task 2: Theme and theme mode

**Files:**
- Create: `lib/app/theme/app_theme.dart`, `lib/app/theme/theme_mode_controller.dart`
- Test: `test/app/theme/app_theme_test.dart`, `test/app/theme/theme_mode_controller_test.dart`

**Interfaces:**
- Produces: `abstract final class AppTheme { static ThemeData light(); static ThemeData dark(); static const Color seed; }`
- Produces: `final themeModeProvider = NotifierProvider<ThemeModeController, ThemeMode>` with `void setMode(ThemeMode mode)`; initial `ThemeMode.system`. (In memory for now; Phase 1 persists it with SharedPreferences.)

- [x] Tests: `light().brightness == Brightness.light`, `dark().brightness == Brightness.dark`, both `useMaterial3 == true`, both `textTheme.bodyMedium!.fontFamily == 'Inter'`; controller starts at `ThemeMode.system` and `setMode(ThemeMode.dark)` changes state.
- [x] Run, see them fail; implement with `ColorScheme.fromSeed` (seed: blood red `0xFFC62828`); run, see them pass.

### Task 3: Router, app widget, placeholder home

**Files:**
- Create: `lib/app/router.dart`, `lib/app/app.dart`, `lib/features/home/presentation/home_screen.dart`
- Modify: `lib/main.dart`
- Test: `test/app/app_test.dart`

**Interfaces:**
- Consumes: `AppTheme`, `themeModeProvider`.
- Produces: `final routerProvider = Provider<GoRouter>`; `abstract final class AppRoutes { static const home = '/'; }`; `class BloodLinkApp extends ConsumerWidget`.

- [x] Tests: app boots inside `ProviderScope` and shows "BloodLink"; tapping the theme toggle switches `Theme.of(context).brightness`; navigating to `/does-not-exist` shows the error screen text "Page not found".
- [x] Run, see them fail; implement; run, see them pass.

### Task 4: README, CI, verification

**Files:**
- Create: `.github/workflows/ci.yml`
- Modify: `README.md`

- [x] CI on push and pull request: checkout, set up Flutter 3.50.3 stable, `flutter pub get`, `dart format --set-exit-if-changed .`, `flutter analyze`, `flutter test`.
- [x] README: what BloodLink is, folder layout, how to run on an Android phone, where the stack doc lives, secrets policy.
- [x] Verify: `flutter analyze` → "No issues found!"; `flutter test` → all pass; `git check-ignore android/app/google-services.json` prints the path.
- [x] If the Android SDK can be installed here, `flutter build apk --debug` succeeds; otherwise report it as not verified.
- [x] Commit and push.
