# Feature Specification: "Sanad Soft Glass" UI Refresh, More Icons & Therapist Search Cards

**Feature Branch**: `feat/2026-12-update-redesign` (Spec `012`)
**Created**: 2026-11-30
**Status**: Draft — Alternative UI Branch for Client Review (Weeks 3–4)
**Input**: Client PDF Items 3 & 7 + Pages 6–11 mockups + Voice Note `105166` + Text `105188` (*"الـ glowing قوي ويحتاج يكون أخف، التعامل معها ما حيكون مريح، بس يكون شوية في تأثير زجاجي جميل، ده بتركه ليك بثق في أفكارك وشغلك"*).

---

## Design Thesis — "Sanad Soft Glass" (Calm Clinical Frosted UI)

The AI mockups in PDF pages 6–11 capture the client's direction (**modern, airy, soft glassmorphism**), while Mohanned himself noted the heavy neon glow and saturated pink/cyan mesh backgrounds would cause visual fatigue during real daily use.

**Our refined direction ("Sanad Soft Glass"):**
- **Calming Ambient Canvas:** Ultra-soft pastel gradient wash (`#F2F8FA` → `#F7F6F9` → `#FAF4F2`, max 8% tint opacity) instead of loud neon blobs — preserving clinical calm and high readability.
- **Restrained Frosted Surfaces:** Translucent white glass cards (`rgba(255,255,255,0.78)` in Light Mode, `rgba(21,27,43,0.78)` in Dark Mode) with crisp `1px` light edge highlight (`rgba(255,255,255,0.85)`) and diffused neutral shadow (`rgba(15,23,42,0.06)`).
- **GPU-Safe Blur Budget:** Apply real `BackdropFilter(sigmaX: 12, sigmaY: 12)` ONLY on persistent chrome (floating Bottom Navigation Bar, Celebration Modal, Top Pill Bar, Profile Hero Card) — NEVER inside scrolling `ListView` items, keeping 60fps smooth on mid-range Android devices!
- **Brand Anchor:** Preserve Sanad's signature Teal `#1594AC` (`primary`) and Deep Teal `#0C5A67` (`primaryDark`) so existing brand trust stays intact.
- **WCAG AA Contrast:** Every text label maintains ≥4.5:1 contrast ratio on glass surfaces (unlike the glowing PDF renders where white status bars and light grey labels wash out).

---

## User Scenarios & Testing *(mandatory)*

### User Story 1 - Redesigned "More" Menu Icons (`تغيير أيقونات قائمة المزيد`) (Priority: P1 — PDF Item 3 & Page 10)

Replace all legacy flat green PNG icons in `lib/features/more/more_screen.dart` with cohesive Soft-Glass pastel icon tiles + crisp duotone vector icons (matching PDF page 10 layout with calmer tones):
- **Services (`الخدمات` — 3-column grid):**
  - `المعالجين` / `Coaches` (soft teal tile + duotone clinician/support icon)
  - `الاختبارات النفسية` (soft mint tile + open assessment notebook icon)
  - `سجل المكالمات` (soft sky-blue tile + phone-heart call icon)
- **Content (`المحتوى` — 2-column horizontal glass cards):**
  - `المدونة` (soft rose-tinted icon badge + open book/pen)
  - `سند بودكاست` (soft lilac/blush icon badge + studio mic)
  - `التمارين` (soft warm-amber icon badge + mindfulness lotus/meditation)
  - `سند تيوب` (soft mint-teal icon badge + play video)
  - `سند ريلز` (soft coral-peach icon badge + vertical reel play — wired to Spec `010`)
- **Subscription & Account (`الاشتراك` / `عام`):** Matching full-width Soft-Glass rows with gold crown/star accent for subscription card.

**Independent Test**: Open More tab in Light Mode, Dark Mode, AR, and EN → verify zero legacy green PNGs remain, all touch targets ≥48×48dp, zero text overflow on 360dp small screens, and all routes navigate accurately.

---

### User Story 2 - Enlarged, Visually Inviting Therapist Selection Cards (Priority: P1 — PDF Item 7 & Pages 6 & 11)

Upgrade `lib/features/therapists/screens/therapy_selection_screen.dart` & `therapy_type_card.dart`:
- Enlarge the 3 consultation type cards (`إرشاد فردي`, `إرشاد زواجي`, `إرشاد مراهقين`) to prominent, tactile Soft-Glass horizontal cards:
  - Minimum height: `92dp` (up from compact rows), generous `20dp` internal padding, `24dp` border radius.
  - Distinct soft-tinted `56×56dp` rounded glass icon container per category (Teal for Individual, Soft Rose Heart for Couples, Warm Amber Smile for Teens).
  - Clear title (`18sp` SemiBold) + concise 1-line reassuring subtitle (e.g., *«مساحة آمنة لدعمك الشخصي وتجاوز الضغوط»*).
  - Clear active selection state: `2px` Teal border + subtle Teal tint wash + checkmark indicator (never harsh neon glow).
- Full-width tactile primary CTA button (`متابعة` / `Continue`) anchored cleanly above the floating bottom bar.
- Refresh the **`حجوزاتي` (My Bookings)** empty state (PDF page 11) with a centered Soft-Glass card, frosted calendar emblem, calm copy (`لا توجد جلسات قادمة`), and `+ احجز جلسة` pill button.

**Independent Test**: Open Therapists tab → verify all 3 enlarged cards fit cleanly above the fold on standard mobile viewports without clipping, tap each card to verify selection feedback, tap Continue → verify existing intake sheet & therapist list flow still work identically.

---

### User Story 3 - Soft-Glass Polish on Key Companion Screens (Priority: P2 — PDF Pages 7–9)

Apply the unified `SanadGlassCard` component & ambient background across:
1. **Profile Screen (PDF p.7):** Soft-glass Teal hero card + VIP badge pill + 4-stat glass bar (wired to unified streak from Spec `008`!) + `بيانات التحديات والشارات` quick-access card + soft-glass notification toggles.
2. **Blog Grid Screen (PDF p.8):** Clean 2-column Soft-Glass image cards with bilingual pill tags (wired to Spec `011`), crisp 2-line title truncation, and `اقرأ المزيد` CTA.
3. **Psychological Tests Screen (PDF p.9):** Soft-glass test cards with alternating calm accent CTA pills (Teal / Warm Terracotta), question count + duration metadata (`16 سؤالاً · 5 دقائق` using proper Arabic CLDR pluralization — fixing the broken `"دقائق • 16 أسئلة"` grammar shown in the PDF mockup!).
4. **Floating Frosted Bottom Navigation Bar:** Subtle frosted pill/dock with centered chat FAB (calm shadow instead of harsh neon ring).

---

## Reusable Theme, Motion & Sound Architecture (`lib/core/theme/` & `lib/core/services/`)

Create centralized design, motion, and quiet-acoustics tokens (detailed in [`DESIGN-SOFT-GLASS.md`](./DESIGN-SOFT-GLASS.md) and [`SOUND-AND-MOTION.md`](./SOUND-AND-MOTION.md)) so every feature (`008`, `009`, `010`, `012`) consumes ONE system:
- `SanadGlassBackground` (ambient breathing aura scaffold wrapper — Light & Dark mode, `RepaintBoundary` isolated)
- `SanadGlassCard` (translucent surface + 1px hairline border + soft diffused shadow; optional `enableBlur` flag defaulting to `false` inside lists for 60fps)
- `SanadGlassIconTile` (pastel tinted squircle + **2px rounded-cap duotone SVG icons** — strict zero-emoji rule per `DESIGN-SOFT-GLASS.md §4`)
- `SanadGlassModal` (for Badge Celebration Modal & bottom sheets with decelerated scale-fade entrance, slow golden halo rays, and rising light motes)
- `SanadMotion` (`SOUND-AND-MOTION.md §4`): shared calm curves (`Cubic(0.22, 1, 0.36, 1)`), spring segmented-pill glide, staggered entrance helper, 3D metallic crest tilt + specular sheen, SVG checkmark draw-in, and automatic `MediaQuery.disableAnimations` fallback.
- `SanadSoundService` (`SOUND-AND-MOTION.md §2–3`): low-latency `-16 LUFS` calm acoustic feedback (`audioplayers` ambient/mixWithOthers mode, respects Silent Switch + auto-mutes during active Zego therapy calls, user-toggleable in Profile).
- Strictly preserves `AppColors.primary (#1594AC)` and `AppColors.primaryDark (#0C5A67)`.

---

## Verification & Quality Gates
- Run `flutter analyze` + widget golden/layout tests across `360×800` (small Android), `393×852` (iPhone 15), and RTL + LTR locales.
- Verify **zero raw emojis** across all UI screens, navigation chrome, More menu, therapist cards, and badge tiers.
- Verify Dark Mode contrast (no white-on-white or unreadable glass borders).
- Verify 60fps scrolling on Blog, Community, and Tests lists (zero `BackdropFilter` inside scrolling list tiles) and confirm all animations gracefully disable under `disableAnimations`.
- Verify `arabic-ui` checklist (proper CLDR pluralization like `16 سؤالاً` instead of `16 أسئلة`, no `تم + مصدر`, proper BiDi isolation).
