# Feature Specification: Auth, Registration & Profile Persistence Critical Fixes

**Feature Branch**: `feat/2026-12-update-redesign` (Spec `007`)
**Created**: 2026-11-30
**Status**: Draft — Planned (Priority P0, Week 1)
**Input**: Client PDF Item 5 ("حل مشكلة تعديل الاسم والصورة + حل مشكلة التسجيل بالإيميل") + WhatsApp video `wa_104376.mp4` (Nov 26), screenshot `wa_104479.jpg` & texts `104480–104488` (Nov 27).

---

## Root-Cause Diagnosis (Codebase-Verified)

1. **Profile Name & Avatar Reverting After App Restart (Confirmed in `wa_104376.mp4`):**
   - `lib/features/profile/providers/profile_provider.dart:120-165` (`updateProfile`) saves `name` and `avatar_url` to Firestore (`users/{uid}`) **without updating Firebase Auth (`updateDisplayName` / `updatePhotoURL`)**.
   - On the very next app launch, `lib/features/auth/providers/auth_provider.dart:623-630` executes:
     ```dart
     await userRef.update({
       'last_login': FieldValue.serverTimestamp(),
       if (firebaseUser.email != null) 'email': firebaseUser.email,
       if (firebaseUser.displayName != null) 'name': firebaseUser.displayName,
       if (firebaseUser.photoURL != null) 'avatar_url': firebaseUser.photoURL,
     });
     ```
     This **unconditionally overwrites** the user's newly saved Firestore `name` and `avatar_url` with the old Google/FirebaseAuth values!
   - Additionally, `lib/features/profile/services/profile_service.dart:13-17` uses `.getCacheFirst()`, risking stale profile reads after edits, and `ProfileScreen` doesn't await/surface upload errors cleanly when saving avatar files.

2. **Intermittent Email Registration Failures & OTP Confusion (`wa_104479.jpg`, 4 reports in 2 weeks):**
   - `lib/features/auth/providers/auth_provider.dart:761-775` (`signUpWithEmail`) creates the account and immediately awaits `_authRepository.sendEmailVerification()`.
   - Known failure modes to audit & fix:
     - Race condition between `createUserWithEmailAndPassword` firing `authStateChanges` (which redirects to `profileIncomplete`) and `sendEmailVerification()` throwing/rate-limiting (`too-many-requests` or network blip) causing the UI to display an error while the account was actually created! On retry, the user hits `email-already-in-use` and is locked out of onboarding.
     - Unclear verification model: Email signup sends a Firebase **verification link** (not a 6-digit OTP), while Phone signup sends an SMS OTP. Users expecting an email OTP or not checking Spam get stuck.
     - Missing server/admin visibility into exact failure step (`admin_signup_health_screen.dart` telemetry check).

3. **Mandatory Profile Fields Enforcement (`104486` — "في ناس بتسجل بالايميل بس بدون الهاتف او لا الهاتف ولا الايميل"):**
   - `lib/features/auth/utils/profile_completion_requirements.dart:24` currently removes `ProfileField.email` on Android/Web (`{...ProfileField.values}..remove(ProfileField.email)`), and phone-only/email-only users can slip through without completing both email and phone where required.
   - Must enforce required fields cleanly while preserving **Apple App Store Guideline 5.1.1 compliance** on iOS (never block Sign in with Apple users on non-essential fields, while ensuring every user has verified contact data appropriate to platform).

---

## User Scenarios & Testing *(mandatory)*

### User Story 1 - Edit Name & Avatar Permanently (Priority: P0)

A signed-in user (Google, Apple, Email, or Phone) opens Profile → Edit Profile, changes their full name and chooses a preset avatar or uploads a photo from gallery, taps Save, force-closes the app, and reopens it. Their updated name and photo remain intact across Home, Profile, and Community.

**Independent Test**: Sign in with Google, edit name to `"اختبار حفظ الاسم"` + select preset avatar #2 + save → force-kill app → relaunch → verify Home header, Profile header, and Firestore `users/{uid}` all retain the edited name and avatar.

**Acceptance Scenarios**:
1. **Given** a Google-authenticated user edits their name or avatar and taps Save, **When** `updateProfile` completes, **Then** Firestore `users/{uid}` persists `name`, `avatar_url`, and `profile_customized: true` (or `name_updated_at` / `avatar_updated_at`), AND `FirebaseAuth.instance.currentUser` is best-effort synced (`updateDisplayName` / `updatePhotoURL` when URL is HTTPS).
2. **Given** a user relaunches the app, **When** `auth_provider.dart` syncs login metadata, **Then** it NEVER overwrites an existing non-empty Firestore `name` or `avatar_url` with Firebase Auth provider defaults; it only backfills when the Firestore field is null or empty.
3. **Given** avatar upload to Firebase Storage fails (offline/permission), **When** user taps Save, **Then** a clear Arabic/English error snackbar is shown and the edit sheet stays open instead of silently failing.
4. **Given** user edits their name, **When** they return to the Home screen, **Then** Home greeting updates immediately via reactive stream/provider (no restart needed).

---

### User Story 2 - Reliable Email Signup & Clear Verification Flow (Priority: P0)

A new user registers using Email + Password, receives clear step-by-step feedback, gets a verification email (with resend + spam folder guidance, or optional phone OTP step during profile completion), and never gets stranded in a half-created state.

**Independent Test**: Register 3 fresh email accounts (normal flow, slow-network simulation, and retry after partial failure) and verify 100% reach Profile Completion → Home with zero false errors and verified Firestore user doc.

**Acceptance Scenarios**:
1. **Given** `createUserWithEmailAndPassword` succeeds, **When** `sendEmailVerification()` fails or rate-limits, **Then** the error is caught non-fatally (user still proceeds cleanly to verification/profile-completion with a `"إعادة إرسال رابط التفعيل"` button) rather than showing a generic signup failure that triggers `email-already-in-use` on retry.
2. **Given** email signup completes, **When** user lands on the verification step, **Then** UI clearly states whether verification is via **Email Link** (with "تحقق من مجلد الرسائل غير المرغوب فيها / Check Spam" + 60s resend cooldown) vs **Phone SMS OTP**, and logs signup funnel diagnostics to `signup_diagnostics` for Admin visibility.
3. **Given** an email is already registered under Google/Phone, **When** user tries Email signup, **Then** localized Arabic/English message tells them which provider to sign in with (`هذا البريد مسجّل مسبقاً عبر Google`).

---

### User Story 3 - Enforce Mandatory Contact Data Without Breaking iOS Review (Priority: P1)

No new user can reach Home without completing mandatory contact info (`firstName`, `lastName`, `phone`, `email`) as configured per platform policy, preventing empty ghost accounts in Admin Dashboard.

**Independent Test**: Attempt to sign up via Email-only (without phone), Phone-only (without email), and Google — verify Profile Completion screen enforces missing required fields with clear validation before setting `has_complete_profile: true`.

**Acceptance Scenarios**:
1. **Given** an Android/Web user signs up via Email, **When** they reach Profile Completion, **Then** `email` is pre-filled (read-only/validated) and `phone` (with country code validation) is required before continuing.
2. **Given** an Android/Web user signs up via Phone OTP, **When** they reach Profile Completion, **Then** `phone` is pre-filled and a valid `email` is required before continuing (fixing the `.remove(ProfileField.email)` gap).
3. **Given** an iOS user signs up via Sign in with Apple (including Hide My Email), **When** they reach Profile Completion, **Then** Apple-provided relay email is accepted, minimal required fields (`firstName`, `lastName`, `phone`, `email`) are cleanly validated in compliance with App Store Guideline 5.1.1, and `has_complete_profile` only flips to `true` after Firestore confirms write success.

---

## Technical Requirements

- **FR-007-1:** Update `lib/features/auth/providers/auth_provider.dart` (`_syncUserData`) so existing non-empty `name`, `avatar_url`, `email`, and `phone` in Firestore are NEVER clobbered by `firebaseUser.displayName` / `photoURL` on login.
- **FR-007-2:** Update `lib/features/profile/providers/profile_provider.dart` (`updateProfile`) to await upload + Firestore write cleanly, emit errors to UI, update `authProvider`'s cached `AuthUser` immediately, and use server-fresh reads on edit/reload.
- **FR-007-3:** Harden `signUpWithEmail` in `auth_provider.dart` + `signup_screen.dart`: isolate `sendEmailVerification()` failure from account creation, audit Firebase Auth email templates & phone SMS OTP quota/SHA-256 fingerprints, and verify Arabic localized error mapping for every `FirebaseAuthException` code.
- **FR-007-4:** Update `lib/features/auth/utils/profile_completion_requirements.dart` + `profile_completion_screen.dart` so both `email` and `phone` are collected consistently across providers while respecting iOS Apple Review compliance.
- **FR-007-5:** Add unit & widget tests covering: (a) Google login does NOT overwrite custom Firestore name/avatar, (b) `updateProfile` survives reload, (c) `signUpWithEmail` tolerates `sendEmailVerification` error gracefully, (d) `missingProfileFields` enforces both email & phone.
