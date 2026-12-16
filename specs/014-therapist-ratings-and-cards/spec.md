# Spec 014 — Therapist Ratings, Post-Session Review & Therapist Card Redesign

**Date:** 2026-12-16
**Sources:**
- `specs/2026-12-16-mohaned-updates/ابديت-التطبيق/ابديت-التطبيق.md`
- Mockups:
  - `10-rate-after-session-app.png` (Post-session rating screen)
  - `11-therapist-profile-rating-app.png` (Profile rating breakdown & reviews)
  - `13-therapist-card-A-horizontal.png` (Card A — Horizontal Compact for Therapist List)
  - `14-therapist-card-B-vertical.png` (Card B — Vertical Prominent for Therapist Profile)
  - `15-therapist-card-C-minimal.png` (Reference minimal option)

---

## 1. Objective

Upgrade the therapist rating & discovery experience across the mobile app, backend, and admin dashboard so clients can seamlessly rate completed real sessions, browse redesigned therapist cards with fair rating visibility (5-review minimum threshold), read verified reviews + therapist replies, and allow admins to moderate abusive comments without altering star ratings.

---

## 2. Core Functional Requirements

### FR-1: Post-Session Rating Flow («كيف كانت جلستك مع الأخصائي؟»)
- Shown after a **completed real booking** (`status == completed`) that has not yet been rated.
- Matches `10-rate-after-session-app.png`:
  - Therapist avatar + name + prompt «كيف كانت جلستك مع الأخصائي/الأخصائية؟» (respecting iOS coaching wording split).
  - 1-tap 1–5 star selector.
  - Optional short comment text field («تعليق اختياري — يظهر باسمك الأول أو مخفياً، باختيارك»).
  - Privacy radio options:
    - `إظهار اسمي الأول` (`Show my first name`)
    - `إخفاء اسمي` (`Hide my name` — default safe choice / user selectable)
  - Primary submit button (`إرسال التقييم`) + Skip button (`تخطي الآن`).
  - Footer note: `التقييم مرة واحدة لكل جلسة مكتملة`.
- **Strict Rules (Client + Firestore Rules + Cloud Function)**:
  1. Exactly **once per completed session** (review document ID == `bookingId`).
  2. **No rating without a real completed booking** owned by `request.auth.uid`.
  3. **No self-rating** (`booking.client_id != booking.therapist_id` and `request.auth.uid != therapistId`).
  4. **No duplicate ratings** for the same booking.
  5. User can skip rating without friction.

### FR-2: 5-Review Minimum Visibility Rule
- **Threshold = 5 reviews (`kMinReviewsToShowAverage = 5`)**:
  - When `reviewCount < 5`: **DO NOT display numeric star average** on Therapist Card or Profile! Display a calm badge **`جديد في سند ثيرابي`** / **`New on Sanad`** (using `جديد في سند` on iOS coaching builds) so a single review neither unfairly penalizes nor artificially inflates a specialist.
  - When `reviewCount >= 5`: Display star icons, numeric average (e.g., `4.8`), and review count (`126 تقييماً` / `126 reviews`).

### FR-3: Therapist Card Redesign (Proposal A for List, Proposal B for Profile)
- **Therapist List (`TherapistCard` — Proposal A: Horizontal Compact)**:
  - Portrait photo, Name + Verified/Licensed badge (`مرخص` / `Certified` on iOS), Specialty, Rating stars + count (or `جديد في سند ثيرابي` badge if `< 5`), Years of experience, Languages (`عربي وإنجليزي` etc.), Nearest available slot, Book Session button, and Price/duration only where already shown in app.
- **Therapist Profile (`TherapistProfileScreen` — Proposal B: Vertical Prominent Header + Rating Breakdown)**:
  - Prominent teal header card with large portrait, licensed badge, name, specialty, years of experience, languages, nearest available slot, and rating display (or `جديد في سند ثيرابي` if `< 5`).
  - **Rating Breakdown Section**:
    - Overall average + count + 5-star row.
    - 5 horizontal progress bars (`5 نجوم`, `4 نجوم`, `3 نجوم`, `نجمتان`, `نجمة`) proportional to `rating_distribution`.
    - Recent reviews list showing: stars, reviewer display label (First name if `!isAnonymous`, else `اسم مخفي` / `Anonymous`), comment (if not hidden by admin moderation), date, and **optional therapist reply** card underneath!
    - Therapists viewing their own reviews (or via therapist portal) can post a single optional reply (`therapist_reply`).

### FR-4: Automatic Stats Aggregation & Admin Moderation
- **Server-Authoritative Aggregation (Cloud Function `onReviewWritten`)**:
  - Triggered on `reviews/{bookingId}` create/update/delete.
  - Recalculates `rating` (rounded to 1–2 decimals), `review_count`, and `rating_distribution` (`{'1': n, '2': n, '3': n, '4': n, '5': n}`) on `therapists/{therapistId}`.
- **Admin Moderation (Hide Comment ONLY — Never Delete Stars)**:
  - Admin dashboard reviews panel/section (in `TherapistDetailScreen` & Moderation Dashboard):
    - Displays all reviews with stars, reviewer name/anonymous flag, comment text, and moderation state.
    - Admin can **Hide Comment** (`comment_hidden: true`) or **Restore Comment** (`comment_hidden: false`) ONLY — **star ratings cannot be deleted or altered by moderation**.
    - Every moderation action **requires a non-empty reason** and appends an immutable entry to `moderation_log` (`action`, `reason`, `moderator_id`, `moderator_name`, `timestamp`).
