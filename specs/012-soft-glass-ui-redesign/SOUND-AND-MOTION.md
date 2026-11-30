# Sanad Quiet Acoustics & Purposeful Motion Specification (Spec 012)

**Branch:** `feat/2026-12-update-redesign`
**Applies To:** Specs `008` (Challenges & Badges), `009` (Community), `010` (Reels), `012` (Soft Glass UI)
**Design Philosophy:** *"Calm Clinical Tactility"* — sound and motion should feel like brushed glass, warm wood, and slow breath. Never arcade beeps, never slot-machine bells, never startling volume spikes.

---

## 1. Acoustic Identity ("Sanad Quiet Acoustics")

Mental wellbeing users often open Sanad late at night, in bed, or during moments of anxiety. Every sound cue must obey four strict rules:
1. **Organic Harmonic Palette:** Built in **C-Major Pentatonic / Lydian** (`C5 523Hz`, `D5 587Hz`, `E5 659Hz`, `G5 784Hz`, `A5 880Hz`, `B5 988Hz`) using soft sine + triangle overtones with rapid warm low-pass decay (ceramic, kalimba, glass bowl feel).
2. **Gentle Loudness Ceiling:** Master peak normalized to **`-16 LUFS`** (soft enough to comfort, clear enough to reward). Never exceeds `900ms` duration.
3. **Silent-Mode & Therapy-Call Immunity:**
   - Strictly obeys iOS hardware Silent Switch (`AudioContextConfig(respectSilence: true)`) and Android Ringer Mode (`RINGER_MODE_NORMAL` only).
   - **Zego VoIP Guard:** Automatically muted whenever `ZegoCallService.isInCall == true` so UI clicks never duck or interrupt a live therapy/coaching session.
4. **User Sovereignty:** Single toggle in Profile → Settings: **`أصوات التفاعل الهادئة`** (`Calm Interaction Sounds`, default `ON`, persisted in Hive + mirrored in user preferences).

---

## 2. Complete Sound & Haptic Cue Catalog

All 8 audio assets are procedurally mastered as tiny mono 44.1kHz `.ogg`/`.wav` clips (`<15 KB` each, `<110 KB` total bundle cost) stored in `assets/sounds/`.

| Cue ID | Asset File | Musical Design & Duration | Haptic Pairing | Trigger Moment | Anti-Spam Cooldown |
|---|---|---|---|---|---|
| `tap_ceramic` | `tap_ceramic.wav` | Filtered sine click `620→380 Hz`, `42ms`, very soft | `HapticFeedback.selectionClick()` | Selecting therapist type card, badge tier preview, More menu tile | `80ms` |
| `pill_glide` | `pill_glide.wav` | Airy upward glide `440→587 Hz`, `95ms`, breathy fade | `HapticFeedback.lightImpact()` | Switching segmented tabs (`الناس` ↔ `من سند`, `البحث` ↔ `حجوزاتي`) | `120ms` |
| `reaction_pop` | `reaction_pop.wav` | Warm kalimba pluck `587→880 Hz`, `110ms` | `HapticFeedback.lightImpact()` | Picking one of the 6 vector Community reactions | `150ms` |
| `comment_drop` | `comment_drop.wav` | Gentle water-drop harmonic `659→988 Hz`, `130ms` | `HapticFeedback.selectionClick()` | Optimistic comment sent (`<50ms` visual + audio sync) | `250ms` |
| `challenge_start` | `challenge_start.wav` | Grounding two-note fifth `392→587 Hz`, `240ms` | `HapticFeedback.mediumImpact()` | Tapping `بدء التحدي` (starts 10h server timer) | `500ms` |
| `timer_unlock` | `timer_unlock.wav` | Luminous rising triad `523→659→784 Hz`, `420ms` | `HapticFeedback.mediumImpact()` | 10-hour verification arc reaches `100%` while screen is open | `1000ms` |
| `task_complete` | `task_complete.wav` | Warm singing-bowl resonance `523 + 659 + 1046 Hz`, `580ms` | Double soft pulse (`10ms`, gap `60ms`, `18ms`) | Tapping `تسجيل الإنجاز` after 10h verification succeeds | `1000ms` |
| `badge_fanfare` | `badge_fanfare.wav` | Serene Lydian harp arpeggio `C5-E5-G5-B5-D6`, `860ms` | Gentle triple wave (`12ms`, `16ms`, `24ms`) | Day-1 Monthly Celebration Modal opens (Gold / Silver / Bronze) | Once per badge |

---

## 3. Flutter Sound Service Architecture

Create `lib/core/services/sanad_sound_service.dart` (Riverpod provider `sanadSoundServiceProvider`):
- **Package:** Add `audioplayers: ^6.1.0` to `pubspec.yaml` (zero conflict with `zego_uikit_prebuilt_call` or `webview_flutter`).
- **Preloading:** Pre-warm `AudioCache` on app boot (non-blocking microtask) using `PlayerMode.lowLatency` for instant `<15ms` tactile trigger with zero UI frame drop.
- **Audio Session Safety:**
  ```dart
  AudioContext(
    iOS: AudioContextIOS(
      category: AVAudioSessionCategory.ambient,
      options: {AVAudioSessionOptions.mixWithOthers},
    ),
    android: AudioContextAndroid(
      isSpeakerphoneOn: false,
      audioFocus: AndroidAudioFocus.none,
      usageType: AndroidUsageType.assistanceSonification,
      contentType: AndroidContentType.sonification,
    ),
  )
  ```
  *Why `ambient` + `mixWithOthers` + `AndroidAudioFocus.none`?* It never pauses the user's background Quran, podcast, or calming music, and never steals focus from Zego voice/video calls!

---

## 4. Expanded Calm Motion Choreography (`lib/core/theme/sanad_motion.dart`)

Building on `DESIGN-SOFT-GLASS.md §5`, these **10 signature animations** elevate Sanad into an executive, deeply comforting experience at locked 60fps:

| # | Animation Component | Visual Choreography | Physics / Timing | Performance & A11y Guard |
|---|---|---|---|---|
| **M1** | **Ambient Breathing Aura** | Two ultra-subtle pastel radial washes behind the scaffold drift slowly (`±14dp` scale `1.0↔1.06`) | `12s` sine loop (`Curves.easeInOutSine`) | `RepaintBoundary`; frozen static frame if `disableAnimations` |
| **M2** | **Staggered Screen Entrance** | Top-to-bottom cards lift `10dp → 0` + fade `0 → 1` on tab entry | `340ms`, `Cubic(0.22,1,0.36,1)`, `+45ms` stagger (max 5 items) | Runs on tab transition only; never blocks scroll |
| **M3** | **Elastic Segmented Pill Glide** | White frosted thumb glides smoothly across dual/quad tabs with slight settle | `270ms`, `Spring(stiffness: 380, damping: 28)` | Paired with `pill_glide` + `lightImpact` |
| **M4** | **Tactile Card Press & Checkmark** | Card compresses to `0.985`, border shifts to `#1594AC`, radio checkmark pops `0.5→1.0` | `140ms` press / `200ms` spring check | Paired with `tap_ceramic` |
| **M5** | **Gold/Silver Metallic Specular Sheen** | Diagonal translucent light beam sweeps across equipped avatar ring & badge crest | `4.5s` cycle (quiet 3.2s rest + 1.3s sweep, opacity `0.28`) | `ShaderMask` on ring only; disabled under reduced motion |
| **M6** | **3D Interactive Crest Tilt** | Pressing or gently dragging Gold/Silver/Bronze crest tilts `±6°` with moving specular highlight | `180ms` spring return | Uses `Matrix4.identity()..setEntry(3,2,0.001)` |
| **M7** | **10-Hour Radial Verification Arc + Unlock Ripple** | Smooth SVG/CustomPainter arc sweeps to `100%`; on unlock, card emits a single expanding teal halo + CTA transforms from muted pill to live teal CTA | `680ms` `Curves.easeOutExpo` + `750ms` ripple | Paired with `timer_unlock` |
| **M8** | **Completion Checkmark Draw-In + Odometer Roll** | Clicking `تسجيل الإنجاز` draws an SVG checkmark (`stroke-dashoffset`), ripples card emerald-teal, sweeps progress bar with liquid shimmer, and rolls `24/30 → 25/30` | `420ms` stroke draw + `600ms` bar sweep | Paired with `task_complete` + double haptic |
| **M9** | **Staggered 6-Reaction Vector Tray** | Floating frosted pill unfolds upward; 6 custom SVG badges pop sequentially (`+25ms`), active hover elevates `-4dp` and scales `1.24` | `220ms` spring stagger | Paired with `reaction_pop` |
| **M10** | **Day-1 Celebration Modal Halo & Motes** | Frosted backdrop fades in (`280ms`), card scales `0.93→1.0` (`360ms`), slow rotating soft golden rays glow behind the hexagonal crest while 4 calm light motes drift upward | `360ms` entrance + `18s` slow halo spin | Zero noisy confetti; paired with `badge_fanfare` |

---

## 5. Quality & Performance Gates
- **Zero Frame Drops:** Verified via Flutter DevTools Timeline on mid-range Android (`<16.6ms` frame build time; zero `BackdropFilter` inside scrolling lists).
- **Audio Focus Verification:** Start a Zego test call → tap UI buttons → verify `SanadSoundService` stays completely silent and never interrupts call audio.
- **Silent Mode Verification:** Flip iOS silent switch → verify zero audio plays while subtle haptics continue gracefully.
- **Reduced Motion Verification:** Enable iOS *Reduce Motion* / Android *Remove Animations* → verify all loops (`M1`, `M5`, `M10` motes/rays) stop cleanly and transitions degrade to instant crossfades.
