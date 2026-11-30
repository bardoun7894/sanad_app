# Implementation Plan: Spec 011 — Bilingual English Tags/Categories for Articles & Exercises

**Branch:** `feat/2026-12-update-redesign` | **Date:** 2026-11-30 | **Priority:** P2 (Week 3)
**Spec:** [`spec.md`](./spec.md)

---

## 1. Architecture & Backward Compatibility

`ContentItem` (`lib/features/content/models/content_models.dart`) already supports bilingual `title`/`titleEn` and `description`/`descriptionEn`, but stores only a single Arabic `category` and `moodTags`. Spec 011 adds non-breaking `category_en` (`String`) and `tags_en` (`List<String>`) fields across Firestore `content/{docId}`, Admin CMS dialogs, and all mobile content screens — with a curated fallback dictionary so older untagged articles still render natural English pills immediately.

---

## 2. File-Level Changes

### A. Data Model & Localization Helper (`lib/features/content/models/content_models.dart`)
1. Add fields to `ContentItem`:
   - `final String categoryEn;` (default `''`, parsed from `json['category_en'] ?? ''`)
   - `final List<String> tagsEn;` (default `const []`, parsed from `json['tags_en']`)
   - Include both in `toJson()` and `copyWith()`.
2. Add `ContentItemLocalization` extension (respecting `CoachingWording.apply` on iOS builds):
   - `String localizedCategory(BuildContext context)`:
     - When locale is English (`en`), return `categoryEn.trim()` if non-empty; else look up a built-in AR→EN legacy dictionary (`العلاج المعرفي السلوكي` → `CBT`, `العلاقات والتواصل` → `Relationships & Communication`, `الأسرة والطفولة` → `Family & Parenting`, `الاضطرابات النفسية` → `Emotional Wellbeing` [iOS-safe via `CoachingWording`], `القلق والتوتر` → `Anxiety & Stress`, `التنفّس والاسترخاء` → `Breathing & Relaxation`); else fall back to `category`.
     - When locale is Arabic (`ar`), return `category` (or `categoryEn` only if Arabic is blank).
   - `List<String> localizedTags(BuildContext context)`:
     - Returns `tagsEn` when English and non-empty; otherwise falls back to `moodTags`.

### B. Admin CMS (`lib/features/admin/screens/cms/content_management_screen.dart`)
1. In both **Article (`المدونة`)** and **Exercise (`التمارين`)** create/edit modals:
   - Place **`الوسم / التصنيف (العربية)`** (`category`) and **`الوسم / التصنيف (الإنجليزية) — Tag (EN)`** (`category_en`) side-by-side (responsive column on narrow widths).
   - Add optional comma-separated **`الوسوم الإضافية (الإنجليزية) — Extra Tags (EN)`** (`tags_en`) field.
   - Persist `category_en` (trimmed) and `tags_en` (non-empty trimmed list) to Firestore `content/{docId}`, and bump `meta/content_revision` so mobile cache refreshes cleanly.
2. In the Admin CMS table/list preview, show a subtle badge indicating whether English tag is filled or missing so editors can quickly spot untranslated items.

### C. Mobile Content Surfaces
Wire `item.localizedCategory(context)` and `item.localizedTags(context)` across:
- `lib/features/content/screens/blog_screen.dart` (2-column Soft-Glass card tag pills + category filter chips)
- `lib/features/content/screens/exercises_screen.dart` (exercise cards + category filter chips)
- `lib/features/content/screens/content_detail_screen.dart` (detail header pill + tag chips)
- `lib/features/content/screens/all_content_screen.dart`
- `lib/features/content/widgets/related_content_section.dart`
- `lib/features/home/widgets/content_cards/article_content_card.dart` & `exercise_content_card.dart`

### D. Filter Deduplication Rule
- Category filter chips filter by the **canonical `category` key** internally while displaying `localizedCategory(context)` as the chip label — preventing duplicate chips when some items share an Arabic category and have English labels.

---

## 3. Verification & Test Plan

| Layer | Test Target | Assertions |
|---|---|---|
| Flutter Unit | `test/features/content/bilingual_tags_test.dart` | `fromJson`/`toJson` round-trip for `category_en` & `tags_en`; EN locale returns `categoryEn`; empty `categoryEn` uses legacy fallback map; AR locale returns Arabic `category`; legacy docs missing `category_en` never throw. |
| Flutter Widget | `test/features/content/blog_exercises_locale_test.dart` | Switching locale AR ↔ EN updates tag pills on Blog & Exercises without overflow or Arabic leakage on tagged items. |
