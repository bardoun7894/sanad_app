# Implementation Plan: Spec 007 — Auth, Registration & Profile Persistence Critical Fixes

**Branch:** `feat/2026-12-update-redesign` | **Date:** 2026-11-30 | **Priority:** P0 (Week 1)
**Spec:** [`spec.md`](./spec.md)

---

## 1. Architecture & Technical Context

- **Mobile Framework:** Flutter (`sdk ^3.10.1`), `flutter_riverpod ^2.6.1`, `firebase_auth ^5.3.1`, `cloud_firestore ^5.4.4`, `firebase_storage ^12.3.2`.
- **Backend Mirror:** Node.js 22 Cloud Functions (`functions/lib/profileCompletion.js`, `functions/index.js`).
- **Testing Stack:** `flutter_test`, `fake_cloud_firestore ^3.1.0`, `mocktail ^1.0.4`, Node `node --test` (`functions/test/profileCompletion.test.js`).
- **Key Constraint:** Preserve Apple App Store Guideline 5.1.1 minimal profile rules on iOS (`profile_platform == 'ios'`) while closing the missing-email / missing-phone gaps on Android & Web.

---

## 2. File-Level Design Changes

### A. Stop Overwriting Custom Name & Avatar on Relaunch (Bug 1)
1. **`lib/features/auth/providers/auth_provider.dart` (`_syncUserData`):**
   - Read existing `users/{uid}` snapshot before updating login metadata.
   - Only backfill `name` if existing Firestore `name` is null/empty or a placeholder (`'User'`, `'مستخدم'`) AND `profile_customized != true`.
   - Only backfill `avatar_url` if existing Firestore `avatar_url` is null/empty AND `profile_customized != true`.
   - Never overwrite non-empty Firestore `email` or `phone` with null provider values.
   - Always update `last_login: FieldValue.serverTimestamp()` and `profile_platform`.
2. **`lib/features/profile/providers/profile_provider.dart` (`updateProfile`):**
   - Await Firebase Storage upload first (re-throwing typed upload errors so the edit sheet stays open and surfaces localized Arabic/English SnackBars instead of swallowing failures).
   - Write `name`, `display_name`, `first_name`, `avatar_url`, `profile_customized: true`, `updated_at: FieldValue.serverTimestamp()` to `users/{uid}`.
   - Best-effort sync `FirebaseAuth.instance.currentUser?.updateDisplayName(name)` and `updatePhotoURL(avatarUrl)` when `avatarUrl.startsWith('https://')` (wrapped in `try/catch` so offline/provider limits never block Firestore persistence).
   - Immediately update `authProvider`'s in-memory `AuthUser` state and invalidate `profileProvider` so Home greeting & Profile header reflect changes without restart.
3. **`lib/features/profile/services/profile_service.dart`:**
   - Add `getProfileFresh(uid)` using `GetOptions(source: Source.serverAndCache)` (preferring server when online, falling back to cache on `unavailable`) for post-edit reloads instead of cache-only reads.

### B. Harden Email Signup & Verification Flow (Bug 2)
1. **`lib/features/auth/providers/auth_provider.dart` (`signUpWithEmail`):**
   - Separate account creation (`createUserWithEmailAndPassword` + initial `users/{uid}` doc creation) from `sendEmailVerification()`.
   - Wrap `sendEmailVerification()` in an isolated `try/catch`: if Firebase throws `too-many-requests` or network error, keep the user signed in, set `emailVerificationSendFailed: true` in auth state, and route cleanly to the verification / profile-completion screen with a working **"إعادة إرسال رابط التفعيل"** (60s cooldown) CTA.
   - Map all `FirebaseAuthException` codes (`email-already-in-use`, `weak-password`, `invalid-email`, `network-request-failed`, `too-many-requests`, `operation-not-allowed`) to clear, actionable AR/EN/FR copy (including provider hint when `fetchSignInMethodsForEmail` or error context indicates Google/Phone account).
2. **`lib/features/auth/screens/signup_screen.dart` & Email Verification UI:**
   - Explicitly clarify **Email Link verification** (with spam-folder tip + 60s resend timer) vs **Phone SMS OTP** so users never wait for a 6-digit email code that does not exist.
   - Log structured non-PII step events (`email_create_start`, `email_create_ok`, `email_verify_sent`, `email_verify_retry_needed`, `profile_complete_ok`) to `signup_diagnostics` for `admin_signup_health_screen.dart`.

### C. Mandatory Contact Data Alignment (Bug 3)
1. **`lib/features/auth/utils/profile_completion_requirements.dart`:**
   - Remove the `.remove(ProfileField.email)` omission on Android/Web so phone-OTP users must provide a valid email, and email-signup users must provide a valid phone number.
   - Keep iOS minimal set (`firstName`, `lastName`, `phone`, `email`) accepting Apple Private Relay emails (`@privaterelay.appleid.com`) per Guideline 5.1.1.
2. **`functions/lib/profileCompletion.js`:**
   - Add `&& !!str(d.email)` to the non-iOS branch of `isMandatoryProfileComplete(d)` so backend admin health checks and mobile gating use one exact contract.
3. **`lib/features/auth/screens/profile_completion_screen.dart`:**
   - Pre-fill email (read-only when authenticated via Email/Google/Apple) or phone (read-only when authenticated via Phone OTP), enforce country-code phone validation + email format validation, and only flip `has_complete_profile: true` after Firestore write confirms.

---

## 3. Verification & Test Plan

| Layer | Test File | What It Verifies |
|---|---|---|
| Flutter Unit | `test/features/auth/profile_persistence_test.dart` | `_syncUserData` never overwrites custom `name`/`avatar_url` when `profile_customized == true`; backfills empty/placeholder fields only. |
| Flutter Unit | `test/features/auth/email_signup_resilience_test.dart` | `signUpWithEmail` survives `sendEmailVerification` error without blocking onboarding; maps auth error codes cleanly. |
| Flutter Unit | `test/features/auth/profile_completion_requirements_test.dart` | Android/Web requires both `email` and `phone`; iOS accepts Apple relay email + minimal fields. |
| Node Unit | `functions/test/profileCompletion.test.js` | Non-iOS profile without `email` returns `false`; with `email` + required fields returns `true`; iOS minimal check passes. |
| Manual Smoke | iOS Simulator + Android Emulator | Google login → edit name + avatar → kill & relaunch → persists across Home, Profile, Community. |

---

## 4. Risks & Rollback

- **Legacy Users Without Email on Android:** Existing users who already have `has_complete_profile: true` from earlier builds could be unexpectedly pulled back into onboarding if gated retroactively. **Mitigation:** Gate new/incomplete signups via `has_complete_profile != true`, and show a dismissible Profile banner for legacy completed users missing email/phone rather than hard-locking them out mid-session.
- **Rollback:** Isolated strictly to `feat/2026-12-update-redesign`; zero destructive Firestore migrations.
