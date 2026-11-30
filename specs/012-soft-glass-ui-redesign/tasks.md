# Tasks: Spec 012 — "Sanad Soft Glass" UI System, Quiet Acoustics & Calm Motion

**Branch:** `feat/2026-12-update-redesign` | **Target:** Week 1 (Core Tokens/Audio/Motion) + Weeks 3–4 (Screen Polish)
**Plans:** [`plan.md`](./plan.md) · [`DESIGN-SOFT-GLASS.md`](./DESIGN-SOFT-GLASS.md) · [`SOUND-AND-MOTION.md`](./SOUND-AND-MOTION.md)

---

## Phase 1: Core Soft-Glass Theme, Motion Helpers & Quiet Acoustics (Week 1)

- [ ] **T012-1** Create `lib/core/theme/soft_glass_tokens.dart` (`ThemeExtension<SoftGlassTokens>` for Light & Dark modes preserving `#1594AC` / `#0C5A67`) and register in `lib/core/theme/app_theme.dart`.
- [ ] **T012-2** Build core reusable widgets: `sanad_glass_background.dart` (`M1` breathing aura), upgraded `glass_card.dart` (`enableBlur: false` default for 60fps lists), `sanad_glass_icon_tile.dart`, and `sanad_segmented_pill.dart` (`M3` spring glide).
- [ ] **T012-3** Create `lib/core/theme/sanad_motion.dart` with shared curves (`calmOut`, `calmSpring`), `SanadStaggeredEntrance` (`M2`), `SanadSpecularSheen` (`M6`), `SanadAnimatedCheckmark` (`M8`), and `SanadGlassModal` (`M10`), all honoring `MediaQuery.disableAnimations`.
- [ ] **T012-4** Add `audioplayers: ^6.1.0` to `pubspec.yaml`, add `assets/audio/` and `assets/icons/soft_glass/` asset entries, and generate/master the 8 `-16 LUFS` quiet acoustic cue files (`sg_tap` .. `sg_celebrate`).
- [ ] **T012-5** Implement `lib/core/services/sanad_sound_service.dart` (iOS `ambient` + `mixWithOthers`, Android `AudioFocus.none`, `vibration` haptics pairing, `zegoCallService.isInCall` mute guard, persisted Settings toggle) + unit tests in `test/core/services/sanad_sound_service_test.dart`.
- [ ] **T012-6** Add `lib/core/l10n/arabic_plurals.dart` implementing authentic 6-category Arabic CLDR pluralization for `يوم`, `سؤال`, `دقيقة`, `تفاعل`, `تعليق` + unit tests.

## Phase 2: Bespoke Zero-Emoji SVG Icon Set

- [ ] **T012-7** Create unified 2px rounded-cap duotone SVG icons under `assets/icons/soft_glass/` for: More Services (`therapists`, `tests`, `calls`), More Content (`blog`, `podcast`, `exercises`, `youtube`, `reels`, `vip_crown`), Therapist categories (`individual`, `couples`, `teens`, `calendar_empty`), and Bottom Nav dock icons.

## Phase 3: Screen Polish Rollout (Weeks 3–4)

- [ ] **T012-8** Redesign `lib/features/more/more_screen.dart` replacing all legacy flat green PNGs with Soft-Glass duotone SVG tiles (3-col Services, 2-col Content including `سند ريلز`, gold VIP row).
- [ ] **T012-9** Upgrade `lib/features/therapists/screens/therapy_selection_screen.dart` & `therapy_type_card.dart` with enlarged `>= 92dp` Soft-Glass cards, `56×56dp` pastel icon squircles, reassuring subtitles, `2px` Teal active selection + `tap` cue, and refreshed `حجوزاتي` empty state.
- [ ] **T012-10** Polish `lib/features/profile/profile_screen.dart` (Soft-Glass Teal hero + `BadgeAvatarFrame`, unified 4-stat bar, `بيانات التحديات والشارات` tile, Quiet Acoustics toggle alongside notification toggles).
- [ ] **T012-11** Polish `lib/features/content/screens/blog_screen.dart` (2-column Soft-Glass image cards with bilingual tag pills from Spec `011`) and `psychological_tests_screen.dart` (Soft-Glass cards, alternating Teal/Terracotta pills, fixed CLDR plural metadata `16 سؤالاً · 5 دقائق`).
- [ ] **T012-12** Upgrade `lib/core/widgets/bottom_nav_bar.dart` to the floating frosted Soft-Glass dock with calm centered chat FAB and `glide` acoustic cue.

## Phase 4: Cross-Screen QA & Verification Gate

- [ ] **T012-13** Add responsive widget tests (`test/features/soft_glass_screens_test.dart`) covering `360×800` & `393×852`, Light & Dark modes, AR RTL & EN LTR, iOS `CoachingWording`, zero raw emojis, and `disableAnimations: true`.
- [ ] **T012-14** Run full suite (`flutter test`, `flutter analyze`, `cd functions && npm test`) and verify 60fps scrolling on Android & iOS before client sign-off.
