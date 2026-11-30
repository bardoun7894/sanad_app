# Implementation Plan: Spec 012 — "Sanad Soft Glass" UI System, Quiet Acoustics & Calm Motion

**Branch:** `feat/2026-12-update-redesign` | **Date:** 2026-11-30 | **Priority:** P1/P2 (Weeks 1 & 3–4)
**Specs:** [`spec.md`](./spec.md) · [`DESIGN-SOFT-GLASS.md`](./DESIGN-SOFT-GLASS.md) · [`SOUND-AND-MOTION.md`](./SOUND-AND-MOTION.md)
**Interactive Prototype:** [`design/2026-12-redesign/sanad-soft-glass-preview.html`](../../design/2026-12-redesign/sanad-soft-glass-preview.html)

---

## 1. Architecture Strategy — Shared Foundation First, Then Screen Rollout

Build the reusable Soft-Glass design primitives, Quiet Acoustics engine, and Calm Motion helpers in `lib/core/` **early (Week 1)** so Specs `008`, `009`, `010`, and `011` immediately inherit one unified visual, audio, and motion language — then execute the full screen polish pass across More, Therapists, Profile, Blog, Psych Tests, and Bottom Nav in Weeks 3–4.

### Non-Negotiable Quality Guardrails
1. **Strict Zero-Emoji Policy:** Zero raw Unicode emojis anywhere in UI chrome, badges, reaction pickers, cards, or empty states. All icons are 2px rounded-cap duotone SVGs (`flutter_svg ^2.0.16`) under `assets/icons/soft_glass/`.
2. **GPU-Safe Blur Budget (60fps Android):** `BackdropFilter(sigmaX: 12, sigmaY: 12)` is permitted ONLY on persistent chrome (floating `BottomNavBar`, Day-1 Celebration Modal, frosted top segmented bar, Profile hero). Scrolling list cards (`SanadGlassCard` default `enableBlur: false`) use crisp translucent surfaces + `1px` bright hairline rim + diffused shadow.
3. **VoIP & Silent-Mode Safe Audio:** `SanadSoundService` uses `audioplayers ^6.1.0` with `AVAudioSessionCategory.ambient` + `mixWithOthers` (iOS) and `AndroidAudioFocus.none` + `assistanceSonification` (Android), paired with `vibration ^3.1.3`, and checks `!zegoCallService.isInCall` before every cue.
4. **WCAG AA & Accessibility:** Text contrast `>= 4.5:1` in Light & Dark modes, touch targets `>= 48x48dp`, automatic reduced-motion fallback when `MediaQuery.of(context).disableAnimations == true`, authentic Arabic CLDR plurals (`16 سؤالاً · 5 دقائق`), and iOS `CoachingWording` compliance.

---

## 2. Core System Modules (`lib/core/`)

### A. Theme & Soft-Glass Primitives (`lib/core/theme/` & `lib/core/widgets/`)
1. **`lib/core/theme/soft_glass_tokens.dart`:**
   - Light & Dark palette extension (`ThemeExtension<SoftGlassTokens>`): preserves `AppColors.primary (#1594AC)` and `AppColors.primaryDark (#0C5A67)`; defines ambient wash (`#F3F8FA` / `#0D1420`), glass card fill (`0.80` / `0.78`), hairline inner/outer rims, pastel squircle tints (teal, rose, amber, mint, sky, plum), and metallic badge gradients (Gold, Silver, Bronze).
   - Wired into `lib/core/theme/app_theme.dart` for both `lightTheme` and `darkTheme`.
2. **`lib/core/widgets/sanad_glass_background.dart`:**
   - Scaffold ambient canvas with two ultra-soft `RepaintBoundary`-isolated breathing radial aura orbs (`M1`, 12s/15s slow drift, disabled when `disableAnimations` is true).
3. **`lib/core/widgets/glass_card.dart` (Upgraded `SanadGlassCard`):**
   - `enableBlur: false` default for 60fps list performance, optional `enableBlur: true` for chrome/modals, 20–24dp radius, crisp 1px rim, diffused shadow.
4. **`lib/core/widgets/sanad_glass_icon_tile.dart`:**
   - Pastel-tinted squircle (`38dp` / `48dp` / `56dp`) rendering bespoke duotone SVGs via `SvgPicture.asset`.
5. **`lib/core/widgets/sanad_segmented_pill.dart`:**
   - Frosted pill switcher with RTL-aware spring thumb glide (`M3`, `270ms`), paired with `SanadSoundService.play(SoundCue.glide)`.
6. **`lib/core/widgets/bottom_nav_bar.dart`:**
   - Upgraded floating frosted dock (`BackdropFilter` sigma 12, `22dp` radius, calm shadow centered chat FAB without harsh neon glow, bespoke duotone SVG nav icons).

### B. Calm Motion System (`lib/core/theme/sanad_motion.dart`)
- Shared curves (`calmOut = Cubic(0.22, 1, 0.36, 1)`, `calmSpring = Cubic(0.34, 1.4, 0.64, 1)`).
- Reusable widgets: `SanadStaggeredEntrance` (`M2`, 45ms stagger), `SanadSpecularSheen` (`M6`, 4.5s metallic gleam), `SanadAnimatedCheckmark` (`M8`, SVG path draw-in), and `SanadGlassModal` (`M10`, scale-fade + rotating golden halo + rising light motes).

### C. Quiet Acoustics Engine (`lib/core/services/sanad_sound_service.dart` + `assets/audio/`)
- Add `audioplayers: ^6.1.0` to `pubspec.yaml` and register `assets/audio/` + `assets/icons/soft_glass/`.
- Master & bundle 8 lightweight `-16 LUFS` `.ogg`/`.m4a` cues (`<= 120 KB` total): `sg_tap`, `sg_glide`, `sg_reaction`, `sg_comment`, `sg_unlock`, `sg_complete`, `sg_badge_equip`, `sg_celebrate`.
- Preload cues lazily into low-latency `AudioPlayer` pool; honor persisted user toggle (`sound_effects_enabled`, default `true`, exposed in Profile → Notification/Sound Preferences) and `zegoCallService.isInCall` mute guard.

---

## 3. Screen-by-Screen Polish Rollout

1. **More Hub (`lib/features/more/more_screen.dart` — PDF Item 3 & p.10):**
   - Replace all legacy flat green PNGs with bespoke duotone SVG squircle tiles:
     - `الخدمات` (3-col vertical glass tiles): `المعالجون`, `الاختبارات`, `سجل المكالمات`.
     - `المحتوى` (2-col horizontal glass tiles): `المدونة`, `سند بودكاست`, `التمارين`, `سند تيوب`, `سند ريلز` (wired to Spec `010`).
     - `الاشتراك`: full-width warm champagne-gold glass row.
2. **Therapist Selection & My Bookings (`lib/features/therapists/screens/therapy_selection_screen.dart` & `widgets/therapy_type_card.dart` — PDF Item 7 & p.6/11):**
   - Enlarge the 3 consultation cards (`إرشاد فردي`, `إرشاد زواجي`, `إرشاد مراهقين`) to `>= 92dp` min height, `20dp` padding, `24dp` radius, `56x56dp` pastel duotone icon squircles, reassuring 1-line subtitles, active `2px` Teal border + checkmark, and full-width `متابعة` CTA.
   - Refresh `حجوزاتي` empty state with centered Soft-Glass card + frosted calendar SVG emblem + `+ احجز جلسة` pill button.
   - Preserve `CoachingWording` mapping (`إرشاد زواجي` → `كوتشينج العلاقات`, etc.) on iOS builds.
3. **Profile Screen (`lib/features/profile/profile_screen.dart` — PDF p.7):**
   - Soft-Glass Teal hero card + `BadgeAvatarFrame` (Spec `008`) + VIP pill + unified 4-stat glass bar + `بيانات التحديات والشارات` tile + Soft-Glass notification & Quiet Acoustics toggles.
4. **Blog Grid (`lib/features/content/screens/blog_screen.dart` — PDF p.8):**
   - 2-column Soft-Glass image cards with bilingual tag pills (Spec `011`), clean 2-line title clamp, `اقرأ المزيد` link.
5. **Psychological Tests (`lib/features/content/screens/psychological_tests_screen.dart` — PDF p.9):**
   - Soft-Glass test cards with alternating Teal / muted Terracotta CTA pills + fixed Arabic CLDR plural helper (`lib/core/l10n/arabic_plurals.dart`: `16 سؤالاً · 5 دقائق` instead of broken `"16 أسئلة"`).

---

## 4. Verification & Performance Gates

| Check | Target | Pass Criteria |
|---|---|---|
| Static & Emoji Lint | `flutter analyze` + custom test | 0 analyzer errors; 0 raw Unicode emojis in redesigned widgets. |
| Sound Safety Unit | `test/core/services/sanad_sound_service_test.dart` | Mutes when `isInCall == true`; mutes when user disables setting; never throws if audio device unavailable. |
| Arabic Plurals & iOS Wording | `test/core/l10n/arabic_plurals_test.dart` | Validates 1/2/3–10/11–99/100+ Arabic CLDR forms (`يوم`/`سؤال`/`دقيقة`) + iOS `CoachingWording` rewrites. |
| Layout & Reduced Motion | `test/features/soft_glass_screens_test.dart` | Zero overflow at `360×800` & `393×852` in AR/EN & Light/Dark; `disableAnimations: true` renders cleanly. |
| GPU Profile | Android DevTools Frame Chart | Zero `BackdropFilter` inside scrolling list tiles; smooth 60fps scroll on Blog, Tests, Community. |
