# Tasks: Spec 011 — Bilingual English Tags/Categories for Articles & Exercises

**Branch:** `feat/2026-12-update-redesign` | **Target:** Week 3 (P2)
**Plan:** [`plan.md`](./plan.md) | **Spec:** [`spec.md`](./spec.md)

---

## Phase 1: Model & Localization Fallback Dictionary

- [ ] **T011-1** Add `categoryEn` (`category_en`) and `tagsEn` (`tags_en`) to `ContentItem` in `lib/features/content/models/content_models.dart` (`fromJson`, `toJson`, `copyWith`, null-safe defaults for legacy documents).
- [ ] **T011-2** Implement `ContentItemLocalization` (`localizedCategory(context)` and `localizedTags(context)`) with curated AR→EN legacy category fallback map and iOS `CoachingWording` support.

## Phase 2: Admin CMS Form & Revision Bump

- [ ] **T011-3** Update Article and Exercise create/edit dialogs in `lib/features/admin/screens/cms/content_management_screen.dart` to include `الوسم (الإنجليزية) — Tag (EN)` (`category_en`) and optional `tags_en` inputs, saving cleanly to `content/{docId}` and bumping `meta/content_revision`.
- [ ] **T011-4** Display EN tag completion indicator in Admin CMS content rows so editors can quickly backfill existing articles & exercises.

## Phase 3: Mobile Content Screens & Filter Chips

- [ ] **T011-5** Wire `localizedCategory(context)` across `blog_screen.dart`, `exercises_screen.dart`, `content_detail_screen.dart`, `all_content_screen.dart`, `related_content_section.dart`, `article_content_card.dart`, and `exercise_content_card.dart`.
- [ ] **T011-6** Ensure category filter chips group by canonical `category` key while rendering localized AR/EN labels (zero duplicate chips).

## Phase 4: Verification Gate

- [ ] **T011-7** Add unit & widget tests in `test/features/content/bilingual_tags_test.dart` and run `flutter test test/features/content/` + `flutter analyze`.
