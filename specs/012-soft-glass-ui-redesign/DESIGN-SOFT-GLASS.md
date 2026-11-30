# Sanad Soft Glass — Design System Tokens & Reference Extract (`012`)

**Branch:** `feat/2026-12-update-redesign`
**Synthesized From:**
- Client PDF mockups (pages 3–11) + Client feedback (`105166`, `105188`): *"الـ glowing قوي ويحتاج يكون أخف، التعامل معها ما حيكون مريح، بس يكون شوية في تأثير زجاجي جميل"*
- `xDesignSkill` inspiration gallery (`design/inspiration/2026-11-30-x-mental-health-wellness-glassmorphism-mobile-app-streaks-badg/`):
  - **Ref #1 (`@uiuxjoy99`)**: Calm mindfulness soft pastel ambient gradient + clean white frosted cards + clear focus ring
  - **Ref #2 (`@uiuxjoy99`)**: Serene dark-mode mental wellness cards (deep slate `#0B0F19` + restrained teal/lavender glass accents)
  - **Ref #9 (`@uifoysal`)**: Frosted glass metric overlay + clean consultation booking cards with high contrast
  - **Ref #11 (`@uiximran`)**: Soft ambient canvas + spacious appointment selection UI
- `arabic-ui` RTL typography & grammar gates + `system-ux` cognitive load & touch target laws

---

## 1. Color & Ambient Canvas Tokens

### Light Mode ("Calm Frosted Day")
| Token | Hex / RGBA | Usage |
|---|---|---|
| `canvasBase` | `#F4F8FA` | Base scaffold background |
| `ambientTealWash` | `rgba(21, 148, 172, 0.08)` | Top-right soft radial mist (radius 260dp) |
| `ambientWarmWash` | `rgba(244, 180, 160, 0.07)` | Mid-left subtle warmth (replaces loud pink neon!) |
| `glassSurface` | `rgba(255, 255, 255, 0.80)` | Cards, list items, settings panels |
| `glassSurfaceElevated` | `rgba(255, 255, 255, 0.90)` | Selected cards, modals, floating bottom nav |
| `glassBorder` | `rgba(255, 255, 255, 0.88)` (inner) + `rgba(15, 23, 42, 0.06)` (outer hairline) | Crisp frosted edge without glow |
| `brandPrimary` | `#1594AC` | Primary CTAs, active tabs, focus rings |
| `brandPrimaryDeep` | `#0C5A67` | Pressed states, Hero card gradient end |
| `textPrimary` | `#162432` | Headlines & body (contrast ≥ 11:1 on glass) |
| `textSecondary` | `#52657A` | Subtitles, metadata (contrast ≥ 5.2:1 on glass) |

### Dark Mode ("Quiet Night Glass")
| Token | Hex / RGBA | Usage |
|---|---|---|
| `canvasBaseDark` | `#0B111B` | Base dark scaffold |
| `ambientTealDark` | `rgba(21, 148, 172, 0.14)` | Subtle top ambient wash |
| `glassSurfaceDark` | `rgba(22, 31, 46, 0.78)` | Dark frosted cards |
| `glassBorderDark` | `rgba(255, 255, 255, 0.10)` | Crisp glass rim in dark mode |
| `textPrimaryDark` | `#F1F5F9` | Headlines & body |
| `textSecondaryDark` | `#94A3B8` | Subtitles |

### Monthly Badge Tier Tokens (`Spec 008`)
| Tier | Ring Gradient | Clasp / Icon Tint | Surface Wash |
|---|---|---|---|
| **Gold (`بطل الشهر` — 100%)** | `#E6B84C` → `#F6DC86` | `#C88A16` | `rgba(230, 184, 76, 0.14)` |
| **Silver (`الملتزم النفسي` — 66%+)** | `#CBD5E1` → `#93C5FD` | `#475569` | `rgba(147, 197, 253, 0.16)` |
| **Bronze (`خطوة السند` — 50%+)** | `#D88A56` → `#E7B089` | `#9A5226` | `rgba(216, 138, 86, 0.14)` |

---

## 2. Blur & Performance Rules (60fps Guarantee)

1. **`BackdropFilter(sigmaX: 12, sigmaY: 12)` ALLOWED ONLY ON:**
   - Floating bottom navigation dock
   - Day-1 Badge Celebration Modal
   - Top segmented tab pill (`الناس` / `من سند ثيرابي`)
   - Fixed modal bottom sheets
2. **`BackdropFilter` FORBIDDEN INSIDE:**
   - Scrollable `ListView` / `GridView` items (Community posts, Blog cards, Psych Tests, More grid) — use `glassSurface` + crisp border + diffused shadow `BoxShadow(color: Color(0x0D0F172A), blurRadius: 18, offset: Offset(0, 6))` for identical visual elegance at 60fps.

---

## 3. Geometry & Touch Targets

- **Card Radius:** `22px` (large cards), `18px` (More tiles & community composer), `999px` (pills, segmented switcher, primary buttons).
- **Therapist Selection Cards (`Item 7`):** Min height `92px`, padding `18px 20px`, icon tile `56×56px` (radius `16px`).
- **More Icon Tiles (`Item 3`):** Services 3-column square cards (`minHeight: 112px`, icon squircle `52×52px`); Content 2-column horizontal cards (`minHeight: 74px`, icon squircle `44×44px`).
- **Minimum Touch Target:** `48×48dp` across all interactive controls (buttons, reactions, nav icons).

---

## 4. Strict Zero-Emoji Iconography Rule

- **ZERO raw system emojis** anywhere in Sanad UI chrome, navigation bars, More menu tiles, therapist cards, status pills, badge tiers, or empty states (aligning with Uplevel X's executive design discipline).
- **Icon System:** Unified **2px rounded-cap duotone vector SVG / Flutter CustomPainter** icons (`stroke-linecap: round`, `stroke-linejoin: round`) with a soft `14%` tinted inner fill layer.
- **Monthly Badge Crests (`Spec 008`):** Bespoke layered vector crests (hexagonal/laurel Gold Master, faceted Silver Achiever, warm hammered Bronze Progress) — never `🥇🥈🥉` system glyphs.
- **Community Reactions (`Spec 009`):** Custom cohesive flat-vector SVG reaction badges (`like`, `love`, `care`, `joy`, `sad`, `angry`) styled in Sanad's muted clinical palette so they feel native to the brand rather than jarring OS emojis.

---

## 5. Purposeful Motion & Animation System

Mental wellbeing motion should feel **calm, grounded, and tactile** — like smooth water or brushed glass, never frantic or cartoonish.

| Interaction | Curve / Physics | Duration | Flutter Implementation |
|---|---|---|---|
| **Screen & Card Stagger Entrance** | `Cubic(0.22, 1.0, 0.36, 1.0)` | `320ms` (`+40ms` stagger, max 4 items) | `AnimatedOpacity` + `AnimatedSlide(Offset(0, 0.04))` |
| **Segmented Pill Glide (`الناس` ↔ `من سند`)** | `Spring(stiffness: 380, damping: 30)` | `260ms` | `AnimatedAlign` / `LayoutBuilder` sliding thumb |
| **Card Tap Feedback** | `Curves.easeOutCubic` | `120ms` | `AnimatedScale(0.985)` + `HapticFeedback.selectionClick()` |
| **Gold/Silver Badge Ring Specular Sheen** | `Curves.easeInOut` | `4.5s` subtle periodic sweep | `ShaderMask` linear gradient sweep (opacity `0.28`, paused if `disableAnimations`) |
| **10-Hour Verification Ring & Unlock** | `Curves.easeOutExpo` | `600ms` arc fill + soft ripple on unlock | `TweenAnimationBuilder` arc painter + single calm pulse |
| **Day-1 Celebration Modal** | `Cubic(0.16, 1.0, 0.3, 1.0)` | `380ms` scale `0.94→1.0` + backdrop blur fade | `showGeneralDialog` + calm upward light motes (zero confetti clutter) |
| **Reaction Tray Pop & Selection** | Staggered spring (`+25ms` per glyph) | `240ms` | Scale `0.6→1.0` + `translateY(8→0)`, hovered icon scales `1.22` |
| **Optimistic Comment Insertion** | `Curves.easeOutCubic` | `220ms` | `AnimatedList` / `SizeTransition` + `FadeTransition` (`<50ms` response) |
| **Accessibility Gate** | Mandatory | — | Honor `MediaQuery.of(context).disableAnimations` (instant crossfade fallback) |

