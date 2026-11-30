# Tasks: Spec 007 — Auth, Registration & Profile Persistence Critical Fixes

**Branch:** `feat/2026-12-update-redesign` | **Target:** Week 1 (P0)
**Plan:** [`plan.md`](./plan.md) | **Spec:** [`spec.md`](./spec.md)

---

## Phase 1: Profile Name & Avatar Persistence (US1)

- [x] **T007-1** Audit `lib/features/auth/providers/auth_provider.dart` (`_syncUserData`) and update login sync so existing non-empty `name`, `display_name`, `avatar_url`, `email`, and `phone` in `users/{uid}` are NEVER overwritten by Firebase Auth provider defaults (`profile_customized` guard).
- [x] **T007-2** Update `lib/features/profile/providers/profile_provider.dart` (`updateProfile`) to await Storage avatar upload with typed error surfacing, persist `profile_customized: true` + `updated_at`, best-effort sync `FirebaseAuth` `updateDisplayName`/`updatePhotoURL`, and refresh `authProvider` immediately.
- [x] **T007-3** Update `lib/features/profile/services/profile_service.dart` to use server-fresh reads (`Source.serverAndCache`) after profile edits instead of stale cache-first reads.
- [x] **T007-4** Update `lib/features/profile/profile_screen.dart` edit sheet to keep the sheet open and show localized AR/EN/FR error SnackBars when avatar upload or Firestore save fails.
- [x] **T007-5** Write unit tests in `test/features/auth/profile_persistence_test.dart` covering Google relogin non-overwrite, empty-field backfill, and `updateProfile` reload persistence.

## Phase 2: Reliable Email Signup & Diagnostics (US2)

- [x] **T007-6** Refactor `signUpWithEmail` in `lib/features/auth/providers/auth_provider.dart` to isolate `sendEmailVerification()` failures from account creation and expose a `resendEmailVerification()` method with 60-second cooldown state.
- [x] **T007-7** Add/verify complete localized Arabic, English, and French error messages in `lib/core/l10n/app_strings*.dart` for every `FirebaseAuthException` code (`email-already-in-use`, `too-many-requests`, `network-request-failed`, `weak-password`, `invalid-email`).
- [x] **T007-8** Update email signup & verification UI (`signup_screen.dart` / email verification view) with clear **Email Link** instructions, spam-folder guidance, and resend countdown button.
- [x] **T007-9** Emit non-PII funnel telemetry to `signup_diagnostics` and verify visibility in `lib/features/admin/screens/admin_signup_health_screen.dart`.
- [x] **T007-10** Write unit tests in `test/features/auth/email_signup_resilience_test.dart` simulating `sendEmailVerification` rate-limit failure and retry flow.

## Phase 3: Mandatory Contact Fields Alignment (US3)

- [x] **T007-11** Update `lib/features/auth/utils/profile_completion_requirements.dart` to require both `email` and `phone` on Android/Web while preserving iOS Guideline 5.1.1 minimal fields and Apple Private Relay support.
- [x] **T007-12** Update `functions/lib/profileCompletion.js` (`isMandatoryProfileComplete`) to require `email` on non-iOS profiles, matching mobile requirements 1:1.
- [x] **T007-13** Update `lib/features/auth/screens/profile_completion_screen.dart` to pre-fill verified email/phone from the auth provider, validate missing contact fields, and confirm Firestore write before setting `has_complete_profile: true`.
- [x] **T007-14** Update `functions/test/profileCompletion.test.js` and add `test/features/auth/profile_completion_requirements_test.dart` covering Android Email-only, Android Phone-only, Google, and iOS Apple Relay flows.

## Phase 4: Verification Gate

- [x] **T007-15** Run `flutter test test/features/auth/`, `node --test functions/test/profileCompletion.test.js`, and `flutter analyze` with zero errors.
