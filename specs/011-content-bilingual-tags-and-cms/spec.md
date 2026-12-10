# Feature Specification: Bilingual English Tags/Categories for Articles & Exercises

**Feature Branch**: `feat/2026-12-update-redesign` (Spec `011`)
**Created**: 2026-11-30
**Status**: Draft — Planned (Priority P2, Week 3)
**Input**: Client PDF Item 6 ("إضافة حقل للوسم في المقالات والتمارين بالإنجليزية").

---

## Problem Statement

Currently `ContentItem` (`lib/features/content/models/content_models.dart:37-95`) has bilingual `title`/`titleEn` and `description`/`descriptionEn`, but only a single Arabic `category` (`String?`) and single `moodTags` (`List<String>`). As a result:
- In the Admin CMS (`lib/features/admin/screens/cms/content_management_screen.dart`), Mohanned cannot enter an English tag/category label when creating or editing Articles or Exercises.
- English-locale mobile users see Arabic category/tag pills on Blog cards (`blog_screen.dart`), Exercises cards (`exercises_screen.dart`), and Content Detail (`content_detail_screen.dart`).

---

## User Scenarios & Testing *(mandatory)*

### User Story 1 - Admin Enters English Tag/Category in CMS (Priority: P1)

When creating or editing an **Article** (`المدونة`) or **Exercise** (`التمارين`) in the Admin Dashboard CMS, the form displays a dedicated **"Tag / Category (English) — الوسم بالإنجليزية"** text field (plus optional comma-separated English tags) right beside the Arabic tag/category field. Saving persists `category_en` and `tags_en` to Firestore `content/{docId}`.

**Independent Test**: Open Admin CMS → Edit an existing Article → fill `"Cognitive Behavioral Therapy"` in `Category (English)` → save → reload Admin CMS and confirm value persists; repeat for an Exercise.

**Acceptance Scenarios**:
1. **Given** Admin opens Add/Edit Article or Exercise dialog, **When** form renders, **Then** both `الوسم (العربية)` (`category`) and `الوسم (الإنجليزية)` (`category_en`) fields are clearly labeled and editable.
2. **Given** an older article has no `category_en` in Firestore, **When** opened in CMS, **Then** the English field starts empty without crashing and saves cleanly once populated.

---

### User Story 2 - Mobile Displays Localized Tag Pills in AR & EN (Priority: P1)

On mobile (Blog 2-column grid, Exercises list, Content Detail, Related Content cards, and Category filter chips), category/tag pills automatically display `categoryEn` when app locale is English (falling back to a built-in dictionary for common legacy categories or Arabic `category` if `categoryEn` is empty), and display `category` when locale is Arabic.

**Independent Test**: Switch app language to English → open Blog and Exercises → verify category badge pills render English text (e.g., `"Relationships & Communication"`, `"Anxiety Relief"`) with zero Arabic leakage on tagged items. Switch back to Arabic → verify Arabic pills render cleanly.

---

## Data Contract & Code Changes

- **Model (`lib/features/content/models/content_models.dart`):**
  - Add `final String categoryEn;` (from `json['category_en'] ?? ''`)
  - Add `final List<String> tagsEn;` (from `List<String>.from(json['tags_en'] ?? [])`)
  - Add `ContentItemLocalization` extension methods: `localizedCategory(BuildContext context)` and `localizedTags(BuildContext context)` with non-empty trim check and clean fallback.
- **Admin CMS (`lib/features/admin/screens/cms/content_management_screen.dart`):**
  - Add `category_en` (and optional `tags_en`) inputs to both Article and Exercise create/edit dialogs and write to Firestore.
- **Mobile UI:**
  - Wire `item.localizedCategory(context)` across `blog_screen.dart`, `exercises_screen.dart`, `content_detail_screen.dart`, `all_content_screen.dart`, and `related_content_section.dart`.
- **Tests:**
  - Unit tests for `ContentItem.fromJson` + `localizedCategory` (EN present, EN empty fallback, AR locale).
