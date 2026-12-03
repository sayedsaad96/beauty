# Design-System Extraction — Figma Make prototype (React/TSX) → Flutter tokens

| Item | Value |
|---|---|
| Source | `docs/design/figma-make-source/src/index.css`, `src/components/ui/DesignSystem.tsx`, `src/App.tsx`. Usage counts come from a grep over all of `src/` unless stated otherwise. |
| Also skimmed | `src/components/overview/UnifiedProjectOverview.tsx`, `src/components/roadmap/FutureCommerceRoadmap.tsx` (**P2 roadmap: NOT V1, must not ship**; `App.tsx:845-855` exposes it as "20 — خارطة الطريق (NOT V1)") |
| Prototype baseline | PRD v1.3 / Design v1.5 (`App.tsx:619`, `:798`). Canonical: PRD v1.4 / Design v1.6. |
| Method | Hex and `text-[Npx]` frequencies come from `rg -o` counts. Contrast ratios use WCAG 2.x relative luminance. Alpha colours are composited onto their actual background before computing. |

> The visual identity is plum + ivory + bronze/rose-gold "foil", Arabic-first editorial typography, and an arched vanity-mirror motif. The recommendations below **keep that identity** and fix accessibility (contrast, minimum type size, focus, motion) plus non-canonical status enums.

---

## 1. Color tokens

### 1.1 Declared tokens (`index.css` `@theme`, lines 3-20)

| Token (CSS) | Hex | Semantic role | Uses across `src/` |
|---|---|---|---|
| `--color-plum` | `#2B2028` | Primary / brand surface (dark), primary text on light | 393 |
| `--color-plum-soft` | `#3D2E39` | Primary gradient start, hover | 6 |
| `--color-ivory` | `#F7F3EF` | App background / card surface / text on dark | 356 |
| `--color-rose` | `#B88489` | Accent (rose-gold), notification dot, foil stop | 24 |
| `--color-rose-soft` | `#F3E7E8` | Accent-soft badge background | 13 |
| `--color-bronze` | `#AA8065` | Secondary / accent, eyebrow text, icons, foil stop | 321 |
| `--color-bronze-soft` | `#F4ECE5` | Selected/soft surface, accent badge background | 72 |
| `--color-nude` | `#DFD2CB` | **Default border / divider**, disabled background | 609 (most used) |
| `--color-nude-light` | `#EDE5E0` | Neutral chip background, segmented track | 26 |
| `--color-charcoal` | `#262124` | Body text | 403 |
| `--color-muted` | `#6E6268` | Secondary text / icons | 391 |
| `--color-success` / `-bg` | `#2C6650` / `#E9F3EE` | Success fg / bg | 114 / 51 |
| `--color-warning` / `-bg` | `#94601E` / `#FAF1E4` | Warning fg / bg | 68 / 41 |
| `--color-danger` / `-bg` | `#9B3737` / `#FAEDED` | Danger fg / bg | 69 / 29 |

> Tokens are declared but almost never used by name. Components hard-code hex values in Tailwind arbitrary classes, such as `bg-[#2B2028]` (for example `DesignSystem.tsx:174-182`). In Flutter, every value must come from a `ThemeExtension`.

### 1.2 Undeclared / hard-coded hexes (recurring)

| Hex | Role | Where (examples) | Uses (`DesignSystem.tsx` + `App.tsx` / all `src/`) |
|---|---|---|---|
| `#E8CDB8` | Champagne / foil highlight; text on plum | `index.css:70,89`; nav active dot `App.tsx:212`; sidebar labels `AdminConsoleApp.tsx:244` | 1 / 43 |
| `#F3DCCB` | Foil stop; active bottom-nav icon on plum | `index.css:72`; `App.tsx:206` | 1 / 2 |
| `#8D545A` | Rose-strong text on rose-soft badges | `DesignSystem.tsx:440,461,482,566,605,639,667` | 7 / 11 |
| `#221A20` | Deepest plum (scrims, frame, admin login bg) | `App.tsx:404,786`; `AdminAuthScreens.tsx:100,164` | 3 / 21 |
| `#1B1419` | Lightbox backdrop | `DesignSystem.tsx:783,818` | 3 / 4 |
| `#151014` | Camera punch-hole | `App.tsx:423` | 1 / 1 |
| `#C49A7E` → `#AA8065` → `#946B52` | Secondary button gradient | `DesignSystem.tsx:176` | 1 each / 2 each |
| `#F5DCDC` | Destructive hover | `DesignSystem.tsx:181` | 1 / 1 |
| `#EAE2DC` | `body` background | `index.css:30` | — / 1 |
| `#E6DDD6` | Desktop stage background | `App.tsx:783,863` | 2 / 2 |
| `#EFE8E2` | Admin workspace background | `AdminConsoleApp.tsx:210` | — / 1 |
| `#E9DFD9` / `#F6EFEA` | Shimmer stops | `index.css:236` | — / 2 / 1 |
| `#FBF8F5` | Card gradient start | `ModelScreens.tsx:224,1334`; `BusinessScreens.tsx:390` | — / 3 |
| `#FFFFFF` | Card surface (as `bg-white`, mostly via class names rather than hex) | many | — |
| `#9AE6B4`, `#FEB2B2` | Code colours in the P2 roadmap only | `FutureCommerceRoadmap.tsx:165,167` | **do not port** |

**Top recurring hexes in `DesignSystem.tsx` + `App.tsx`:** `#2B2028` 50, `#DFD2CB` 50, `#AA8065` 46, `#6E6268` 31, `#262124` 28, `#9B3737` 24, `#F7F3EF` 21, `#94601E` 20, `#2C6650` 19, `#FAF1E4` 12, `#FAEDED` 11, `#F4ECE5` 11, `#EDE5E0` 11, `#E9F3EE` 10, `#F3E7E8` 7, `#8D545A` 7, `#B88489` 5.
**Admin files:** `#DFD2CB` 178, `#F7F3EF` 101, `#262124` 96, `#2B2028` 91, `#6E6268` 90, `#AA8065` 46, `#2C6650` 35.

### 1.3 Gradients & special fills

| Name | Definition | Source |
|---|---|---|
| Foil text | `linear-gradient(100deg, #AA8065 0%, #E8CDB8 28%, #B88489 52%, #F3DCCB 72%, #AA8065 100%)`, `background-size 220%`, animated | `index.css:66-80` |
| Hairline gold | `linear-gradient(90deg, transparent, #AA8065 20%, #E8CDB8 50%, #AA8065 80%, transparent)`, 1px | `index.css:83-93` |
| Light bloom | two radial gradients: `rgba(232,205,184,.35)` at 80%/10%, `rgba(184,132,137,.22)` at 10%/90% | `index.css:110-114` |
| Primary button | `linear-gradient(135deg, #3D2E39, #2B2028 55%, #221A20)` | `DesignSystem.tsx:174` |
| Secondary button | `linear-gradient(135deg, #C49A7E, #AA8065 55%, #946B52)` | `DesignSystem.tsx:176` |
| Active nav pill | `linear-gradient(135deg, #3D2E39, #2B2028)` | `App.tsx:206` |
| Empty-state arch | `linear-gradient(180deg, #F4ECE5, #F7F3EF)` | `DesignSystem.tsx:974` |
| Shimmer | `linear-gradient(90deg, #E9DFD9, #F6EFEA 45%, #E9DFD9 90%)` | `index.css:235-238` |

### 1.4 WCAG contrast (computed)

Thresholds: 4.5:1 for body text, 3:1 for large text (≥ 18.66px bold / 24px regular) and for non-text UI boundaries (WCAG 1.4.11).

| Pair (fg on bg) | Ratio | Body text? | Where it occurs |
|---|---|---|---|
| Charcoal `#262124` on ivory `#F7F3EF` | **14.35** | Pass | Body copy everywhere |
| Muted `#6E6268` on ivory `#F7F3EF` | **5.27** | Pass | Secondary copy |
| White on rose `#B88489` | **3.13** | **FAIL** (large only) | Unread badge 10px `DesignSystem.tsx:280` |
| White on bronze `#AA8065` | **3.51** | **FAIL** (large only) | Secondary button `DesignSystem.tsx:176`; active admin nav 12.5px `AdminConsoleApp.tsx:262`; CTA pills `App.tsx:417,618,811` |
| `#F3DCCB` on plum `#2B2028` | **11.87** | Pass | Active bottom-nav icon `App.tsx:206` |
| Muted `#6E6268` on white | **5.82** | Pass | Card secondary copy |
| White on secondary-gradient light end `#C49A7E` | **2.54** | **FAIL** | Secondary button top-left |
| Bronze `#AA8065` text on ivory | **3.18** | **FAIL** | Eyebrows/labels 10.5-13px (`DesignSystem.tsx:132`, `:87`; ~320 bronze uses) |
| Bronze `#AA8065` on white | **3.51** | **FAIL** | Mono codes, captions in admin |
| Bronze `#AA8065` on bronze-soft `#F4ECE5` | **3.00** | **FAIL** | `AWAITING_DEPOSIT`, `TFP_EXCHANGE`, `PROMOTIONAL_GRANT`, `MANUAL_REVIEW`, `pro_access` badges (`DesignSystem.tsx:408,496,544,610,663`) |
| Bronze `#AA8065` on plum | **4.47** | **FAIL** (marginal) | Flag keys `AdminAnalyticsSettingsAudit.tsx:719` |
| Success `#2C6650` on `#E9F3EE` | 5.93 | Pass | Success badges |
| Warning `#94601E` on `#FAF1E4` | 4.75 | Pass (marginal) | Warning badges |
| Danger `#9B3737` on `#FAEDED` | 6.14 | Pass | Danger badges |
| Rose-strong `#8D545A` on `#F3E7E8` | 4.91 | Pass | Rose badges |
| Muted on nude-light `#EDE5E0` | 4.68 | Pass (marginal) | Segmented tabs inactive |
| Muted on nude `#DFD2CB` | **3.94** | **FAIL** | Muted text on nude chips / disabled |
| Placeholder `#6E6268` @75% on white | **3.39** | **FAIL** | `SearchField` `DesignSystem.tsx:317` |
| Disabled text (`#6E6268` @60% on `#DFD2CB` @60%) | 2.24 | Exempt (disabled), but too faint | `DesignSystem.tsx:192` |
| Nude border `#DFD2CB` vs ivory / white | **1.34 / 1.48** | **FAIL 1.4.11** for input boundaries | All inputs (e.g. `DesignSystem.tsx:317`, admin forms) |
| Outline-button border `#2B2028` @25% on ivory | 1.66 | FAIL 1.4.11 | `DesignSystem.tsx:178` |
| Champagne `#E8CDB8` @75% on plum | 6.46 | Pass | Admin sidebar group labels |
| `#DFD2CB` on plum | 10.61 | Pass | Admin sidebar items |
| White on success / warning / danger (toasts) | 6.72 / 5.32 / 7.01 | Pass | `App.tsx:436-441` |

**Accessible replacements (computed):**

| New token | Hex | Result |
|---|---|---|
| `bronzeText` (text/icon on light) | `#86604A` | 5.02 on ivory, 4.75 on bronze-soft, 5.55 on white |
| `onBronze` button fill | `#86604A` (or a gradient `#946B52`→`#805B46`) | white-on 5.55 to 6.0 |
| `roseStrong` (badge fill with white text) | `#8D545A` (already in code) | white-on 5.92 |
| `borderStrong` (input/outline boundary) | `#8F8288` | 3.33 vs ivory, 3.67 vs white |
| `placeholder` | `#74686E` | 5.32 on white, 4.82 on ivory |
| Keep `#DFD2CB` for decorative dividers only | — | — |

---

## 2. Typography

### 2.1 Families (`index.css:22-24`, `:43-49`)

| Token | Stack | Role | Uses |
|---|---|---|---|
| `--font-sans` | "IBM Plex Sans Arabic", system-ui | UI and body (Arabic + Latin) | default on `body` (`index.css:32`) |
| `--font-display` / `.font-editorial` | "Amiri", "IBM Plex Sans Arabic", serif | Arabic editorial headings | 70 |
| `--font-wordmark` / `.font-wordmark` | "Cormorant Garamond", Georgia | **Latin-only** wordmark "BEAUTY STUDIO" + italic eyebrows (`DesignSystem.tsx:76`, `:132`) | 9 |
| `font-mono` (Tailwind default) | system mono | IDs, codes, request IDs (admin) | 24 |

Notes: Cormorant Garamond has no Arabic glyphs, so never apply it to Arabic text. `TEMPORARY_WORDMARK = "BEAUTY STUDIO"` (`DesignSystem.tsx:37`) is a placeholder brand. Font loading is not declared in `index.css`. The Flutter app must bundle the fonts (see licensing note §6).

### 2.2 Size frequency (`text-[Npx]`, all of `src/`)

| px | Uses | | px | Uses | | px | Uses |
|---|---|---|---|---|---|---|---|
| **9.5** | 7 | | 13.5 | 57 | | 21 | 11 |
| **10** | 49 | | 14 | 35 | | 22 | 10 |
| **10.5** | 81 | | 14.5 | 38 | | 23 | 4 |
| **11** | 263 | | 15 | 31 | | 24 | 12 |
| **11.5** | 194 | | 15.5 | 17 | | 25 | 11 |
| 12 | 243 | | 16 | 30 | | 26 | 14 |
| 12.5 | 143 | | 17 | 9 | | 27-30 | 8 |
| 13 | 136 | | 18-20 | 21 | | 32-42 | 5 |

- **31 distinct sizes.** 594 of 1,429 occurrences (**41.6%) are below 12px**, and 1,173 (**82%) are below 14px**.
- In `DesignSystem.tsx` + `App.tsx`: 11px ×27, 12px ×12, 11.5px ×10, 12.5px ×9, 10.5px ×7, 10px ×6.
- In admin: 11px ×76, 11.5px ×63, 12px ×56, 12.5px ×53, 10.5px ×20, 10px ×10, 9.5px ×1.
- Below-minimum hotspots:
  - Bottom-nav labels 10.5px (`App.tsx:216`)
  - Unread badge 10px (`DesignSystem.tsx:280`)
  - Status bar 11px (`App.tsx:410`)
  - All status badges 10.5-11px (`DesignSystem.tsx:427`, `:448`, `:585`, `:620`)
  - Guided-flow strip 10-10.5px (`App.tsx:459`, `:462`)
  - CMS preview badge 9.5px (`AdminCmsAndModeration.tsx:411`)
  - Admin sidebar group 10px (`AdminConsoleApp.tsx:244`)
  - Body descriptions at 12-12.5px across all screens

### 2.3 Weights & line heights

| Property | Values (uses) |
|---|---|
| Weight | `font-semibold` 410, `font-medium` 206, `font-bold` 203, `font-normal` 3. Effectively 500/600/700; 400 is almost never used, so body text renders heavier than intended. |
| Line height | `leading-relaxed` (1.625) 105, `leading-snug` (1.375) 11, `leading-tight` (1.25) 6, `leading-none` 2, `leading-[1.12/1.16/1.2/1.25]` (hero headings) 4. Most text inherits the Tailwind default 1.5. |
| Letter-spacing | Wordmark `tracking-[0.22em]`/`[0.24em]` (`DesignSystem.tsx:66-69`); TOTP `tracking-[0.45em]` (`AdminAuthScreens.tsx:133`); `tracking-wider` ×5, **including on Arabic text** (`AdminConsoleApp.tsx:244`), which breaks Arabic letter joining |
| Numerals | `.tabular-nums` (`index.css:51-53`). `formatEgp` uses `ar-EG` digits (`DesignSystem.tsx:39-41`). |

### 2.4 Proposed consolidated scale

The Android scale uses sp, with captions ≥ 12sp and body ≥ 14sp. Arabic line height is ≥ 1.5 for body. Headings use Amiri; everything else uses IBM Plex Sans Arabic.

| Flutter `TextTheme` slot | Size / weight / height | Family | Replaces prototype sizes |
|---|---|---|---|
| `displaySmall` | 34 / 700 / 1.25 | Amiri | 32-42 (hero) |
| `headlineLarge` | 28 / 700 / 1.3 | Amiri | 27-30 |
| `headlineMedium` | 24 / 700 / 1.3 | Amiri | 23-26 (section titles, admin H2) |
| `headlineSmall` | 21 / 700 / 1.35 | Amiri | 19-22 (`SectionHeading` 21, sheet title 19) |
| `titleLarge` | 18 / 600 / 1.4 | Plex | 17-18 |
| `titleMedium` | 16 / 600 / 1.45 | Plex | 14.5-16 (card titles, AppBar 16) |
| `titleSmall` | 14 / 600 / 1.45 | Plex | 13.5-14 bold labels |
| `bodyLarge` | 16 / 400 / 1.6 | Plex | long-form copy |
| `bodyMedium` | **14** / 400 / 1.6 | Plex | 12-14 body/descriptions (12.5, 13, 13.5) |
| `bodySmall` | 13 / 400 / 1.55 | Plex | dense secondary lines (prev. 12) |
| `labelLarge` | 14 / 500 / 1.3 | Plex | buttons (prev. 13-14) |
| `labelMedium` | 13 / 500 / 1.3 | Plex | chips, tabs (prev. 12.5) |
| `labelSmall` | **12** / 500 / 1.3 | Plex | badges, nav labels, captions, timestamps (prev. 9.5-11.5) |
| `wordmark` (extension) | 15/20/28, 600, letterSpacing 0.22em | Cormorant Garamond | Latin wordmark only |
| `mono` (extension) | 12-13 / 500 | Roboto Mono / platform mono | IDs, codes (admin) |

Admin (desktop web) mirrors this scale in px. Minimum 12px for metadata, 14px for table and body text, 13px allowed only for dense table secondary lines.

---

## 3. Spacing, radius, elevation, surfaces

| Category | Extracted values (uses) | Recommendation |
|---|---|---|
| Padding | `p-4` 222, `px-3` 149, `p-3` 109, `px-2.5` 94, `py-0.5` 83, `py-3` 80, `p-3.5` 67, `p-5` 61, `px-4` 43 (screen gutter `px-4` in AppBar `DesignSystem.tsx:229`), `p-6` 22, `p-7/p-8` 10 | 4-pt scale: 2, 4, 6, 8, 10, 12, 14, 16, 20, 24, 32. Screen gutter 16; card padding 16 (mobile) / 20 (admin). |
| Gaps | `gap-2` 224, `space-y-3` 140, `space-y-1` 127, `gap-3` 110, `space-y-4` 97, `gap-1.5` 84 | Same scale |
| Radius | `rounded-2xl` (16) 279, `rounded-xl` (12) 274, `rounded-full` 176, `rounded-3xl` (24) 71, `rounded-lg` (8) 27, `rounded-md` 6. Special: bottom sheet top 30 (`DesignSystem.tsx:743`), login card 32 (`AdminAuthScreens.tsx:166`), CMS phone 34 (`AdminCmsAndModeration.tsx:379`), device frame 44 (`App.tsx:404`) | `radiusSm 8`, `radiusMd 12` (inputs, chips-square), `radiusLg 16` (buttons, cards), `radiusXl 24` (hero cards), `radiusSheet 30`, `pill 999` |
| Arch motif | `.arch` = `999px 999px 22px 22px` (`index.css:58-60`), `.arch-sm` = `999px 999px 14px 14px` (`:61-63`); used 15 + 4× (empty state `DesignSystem.tsx:974`, skeleton `:1000-1001`, CMS thumb `AdminCmsAndModeration.tsx:408`) | Flutter `BorderRadius.only(topLeft/topRight: Radius.circular(999→ height/2), bottomLeft/bottomRight: 22)`. Wrap in a `ArchClip` widget. Use on imagery only, never on interactive containers with text. |
| Shadows | primary btn `0 8 20 rgba(43,32,40,.22)` + inset `0 1 0 rgba(232,205,184,.25)` (`DesignSystem.tsx:174`); secondary `0 8 18 rgba(170,128,101,.32)` + inset white .3 (`:176`); card-lift hover `0 14 30 rgba(43,32,40,.12)` (`index.css:124`); bottom nav `0 -8 24 rgba(43,32,40,.05)` (`App.tsx:189`); active nav pill `0 6 14 rgba(43,32,40,.25)` (`:206`); toast `0 12 30 rgba(38,33,36,.25)` (`:446`); device frame `0 28 80 rgba(38,33,36,.34)` (`:404`). Tailwind `shadow`×17, `shadow-xl`×8, `shadow-lg`×6, `shadow-2xl`×6 | 3 elevation tokens: `elev1` (card) `0 2 8 @8%`, `elev2` (button/nav) `0 8 20 @22%`, `elev3` (sheet/toast/modal) `0 12 30 @25%`, all tinted plum `#2B2028` |
| Borders | 1px `#DFD2CB` default; `border-2 #2B2028` for selected/detail panels (`AdminDashboardAndUsers.tsx:571`); alpha borders `/20-/45` on badges | Split `divider` (`#DFD2CB`, decorative) vs `borderStrong` (`#8F8288`, inputs/outline buttons, ≥3:1) |
| Hairline gold | `.hairline-gold` 1px gradient (`index.css:83-93`); `Ornament` (`DesignSystem.tsx:115-121`); top of bottom nav (`App.tsx:191`) | Decorative `Container(height: 1, decoration: gradient)`. Mark as `ExcludeSemantics`. |
| Grain | `.grain::after` SVG fractal noise, opacity .07, multiply (`index.css:96-107`); 11 uses | Pre-rendered tiling PNG overlay at 6-7% on hero/plum surfaces only. Skip it on low-end devices. |
| Light bloom | `.light-bloom` radial gradients (`index.css:110-114`); 7 uses (admin login/MFA) | `RadialGradient` stack in a `DecoratedBox` |
| Glass / blur | `backdrop-blur-md` ×22 (AppBar transparent `DesignSystem.tsx:230`, bottom nav `App.tsx:189`, CMS badge), `backdrop-blur-[2px]` scrims (`DesignSystem.tsx:734`, `AdminAuthScreens.tsx:312`) | `BackdropFilter(ImageFilter.blur(12))` only on AppBar/bottom nav over imagery. Scrim = `#262124` @50% (no blur needed on Android for performance). |

---

## 4. Motion

| Name | Keyframes | Duration / easing / iteration | Class & uses | Source |
|---|---|---|---|---|
| foil-sweep | bg-position 0% → 100% → 0% | 7s ease-in-out infinite | `.text-foil` (5) | `index.css:79`, `:131-139` |
| rise-in | opacity 0→1, translateY 14→0 | 0.7s `cubic-bezier(.2,.7,.2,1)` both | `.animate-rise` (15) + `.delay-1..4` (.08/.16/.26/.38s) | `:140-149`, `:214-216`, `:240-251` |
| screen-in | opacity 0→1, translateY 6→0 | 0.38s `cubic-bezier(.2,.7,.2,1)` | `.animate-screen` (screen transitions, `App.tsx:484`) | `:150-159`, `:217-219` |
| ken-burns | scale 1.04→1.14, translate −1.5% | 18s ease-in-out infinite alternate | `.animate-ken-burns` (4) | `:160-167`, `:220-222` |
| sheet-up | translateY 100%→0 | 0.42s `cubic-bezier(.2,.8,.2,1)` | `.animate-sheet` (BottomSheet `DesignSystem.tsx:743`) | `:168-175`, `:223-225` |
| fade-in | opacity 0→1 | 0.3s ease-out | `.animate-fade` (sheet scrim `DesignSystem.tsx:734`) | `:176-183`, `:226-228` |
| shimmer | bg-position −200%→200% | 1.6s linear infinite | `.shimmer` (skeleton `DesignSystem.tsx:994-1001`) | `:184-191`, `:235-239` |
| sparkle | opacity .25→1, scale .8→1.1, rotate 0→45° | 3.2s ease-in-out infinite | `.animate-sparkle` (empty state `DesignSystem.tsx:975`) | `:192-202`, `:229-231` |
| toast-in | opacity 0→1, translateY −10→0, scale .98→1 | 0.35s `cubic-bezier(.2,.8,.2,1)` | `.animate-toast` (`App.tsx:446`) | `:203-212`, `:232-234` |
| card-lift (transition) | translateY −2px + shadow on hover; scale .985 active | 0.35s `cubic-bezier(.2,.7,.2,1)` | `.card-lift` (5) | `:117-128` |
| Micro-interactions | `active:scale-[0.98]` buttons, `active:scale-95` nav, `transition-all duration-200` (Button), `duration-300` (nav pill, admin sidebar), image hover zoom `duration-500/700` (`ClientScreens.tsx:390,416,478,…`) | — | — | `DesignSystem.tsx:174-188`; `App.tsx:201,204`; `AdminConsoleApp.tsx:213` |

**Reduced motion:** `@media (prefers-reduced-motion: reduce)` disables the 9 animation classes (`index.css:253-264`). It does **not** cover:
- `.card-lift` transforms
- `active:scale-*`
- `transition-all` on the sidebar and nav pill
- image hover-zoom transitions
- `animate-spin` (1 use)

Flutter mapping: read `MediaQuery.disableAnimations` / `AccessibilityFeatures.disableAnimations`. When set, use 0ms durations and swap Ken-Burns and foil-sweep for static frames. Suggested tokens:
- `motionFast` = 200ms
- `motionBase` = 350ms
- `motionScreen` = 380ms
- `motionSheet` = 420ms
- `motionEnter` = 700ms
- `easeStandard` = `Cubic(0.2, 0.7, 0.2, 1)`
- `easeEmphasized` = `Cubic(0.2, 0.8, 0.2, 1)`

---

## 5. Component catalog

### 5.1 Exported from `DesignSystem.tsx`

| Component | Line | Props / variants | States | Usage notes / issues |
|---|---|---|---|---|
| `TEMPORARY_WORDMARK` | 37 | const "BEAUTY STUDIO" | — | Placeholder brand name. Replace before launch. |
| `formatEgp` | 39 | `amount` → `"1٬500 ج.م"` (ar-EG) | — | Keep. Flutter: `NumberFormat.currency(locale:'ar_EG', symbol:'ج.م')`. |
| `getRoleLabelAr` | 43 | `UserRole` → Arabic label | — | Roles: guest, client, makeup_artist, beauty_center, model |
| `Wordmark` | 58 | `size sm/md/lg`, `light`, `foil`, `subtitle` | foil animated | `dir="ltr"`; sizes 15/20/28px; subtitle 11px (→ 12) |
| `Sparkle` | 98 | `className`, `animated` | sparkle anim | Decorative SVG, `aria-hidden` ✔ |
| `Ornament` | 115 | `className` | — | Hairline + sparkle divider |
| `SectionHeading` | 124 | `eyebrow` (Latin italic), `title` (Amiri 21), `actionLabel`, `onAction` | — | Eyebrow bronze 13px on ivory = 3.18:1 (fail) → `bronzeText` |
| `Button` | 160 | `variant` primary / secondary / outline / nude / destructive / ghost; `size` md (48h, 14px) / sm (40h, 13px); `fullWidth`; `icon` | hover, active scale .98, disabled | **No focus-visible style.** sm 40px < 48dp touch target on Android. Secondary white-on-bronze fails contrast. No loading state. |
| `AppBar` | 203 | `title`, `subtitle`, `showWordmark`, `onBack`, `roleBadge`, `onOpenRoleSwitcher`, `unreadNotifications`, `onOpenNotifications`, `trailing`, `transparent` | sticky, blur | Back uses `ArrowRight` (RTL-correct). Role-switcher chip is prototype tooling. 40px icon buttons → 48dp. |
| `SearchField` | 292 | `value`, `onChange`, `placeholder`, `onOpenFilters`, `activeFilterCount` | clear button, filter count | Clear button lacks `aria-label` (`:320-326`). Placeholder fails contrast. |
| `FilterChip` | 348 | `label`, `active`, `onClick` | active/inactive | No `aria-pressed`. 36px height → 48dp hit area. |
| `SegmentedTabs` | 366 | `options[{id,label,count}]`, `value`, `onChange` | active | Not exposed as a tablist (no `role="tab"`) |
| `BookingStatusBadge` | 400 | `BookingStatus` (9) | — | Enum matches canonical (`Design v1.6:230`) ✔ |
| `DepositStatusBadge` | 434 | `DepositStatus` (5) | — | **Non-canonical:** missing `INSTRUCTIONS_SHOWN`, `FAILED_OR_DISPUTED`, `REFUNDED` (`Design v1.6:231`) |
| `AgreementStatusBadge` | 455 | `AgreementStatus` (6) | — | **Non-canonical:** missing `READY_TO_CONFIRM` (PRD v1.4:332) |
| `DeliverableStatusBadge` | 477 | `DeliverableStatus` (4) | — | **Non-canonical:** missing `DISPUTED`, `WAIVED` (`Design v1.6:691`) |
| `PaymentTrackBadge` | 494 | `PaymentTrackStatus` = TFP_EXCHANGE / PENDING / MARKED_SENT / CONFIRMED_RECEIVED (`prototype.ts:359`) | — | **Non-canonical:** canonical `NOT_APPLICABLE, AWAITING_PAYMENT, MARKED_SENT, RECEIVED_CONFIRMED, DISPUTED, REFUND_PENDING, REFUNDED` (`Design v1.6:669,684`) |
| `TrustBadge` | 515 | `kind` phone / photo / photo_pending / pro_access; `onClick` (tap-to-explain) | — | Good honest-badge pattern. `pro_access` bronze-on-bronze-soft 3.0:1 (fail). |
| `BookingOriginBadge` | 561 | `BookingOriginSource` | — | **Non-canonical:** includes deprecated `RETURNING_CLIENT`, lacks `UNKNOWN` (PRD v1.4:225; `prototype.ts:15-19`). Labels mention commissions ("٠٪ عمولة"); commission is P1 (FR-M03). |
| `ContractEligibilityBadge` | 592 | `ModelContractEligibilityState` | — | **Non-canonical:** `ELIGIBLE_FOR_AGREEMENT / MANUAL_REVIEW / NOT_ELIGIBLE` vs canonical `PENDING_REVIEW, ADDITIONAL_EVIDENCE_REQUIRED, ELIGIBLE, INELIGIBLE` (PRD v1.4:350) |
| `SubscriptionStateBadge` | 627 | `SubscriptionState` (`prototype.ts:442-448`) | — | `PRO_ACTIVE`, `BILLING_PENDING`, `CANCEL_SCHEDULED` assume paid billing. `PAID_SUBSCRIPTIONS` is OFF in V1 (`Design v1.6:912`), so hide these until billing ships. |
| `EntitlementOriginBadge` | 655 | `PAID_VERIFIED / PROMOTIONAL_GRANT / TRIAL / FREE_BASE` | — | Good separation ("٠ ج.م • ليست إيراداً"). Keep. |
| `PromotionalGrantStatusBadge` | 685 | `ACTIVE / EXPIRING_SOON / EXPIRED / REVOKED` | — | Aligns with grant lifecycle. `EXPIRING_SOON` is a derived display state; derive it from `expires_at`. |
| `RatingStars` | 716 | `rating`, `count` | — | Star fill bronze; numeric label present ✔ |
| `BottomSheet` | 725 | `open`, `onClose`, `title`, `subtitle`, `children` | scrim fade, sheet-up | Drag handle visual only. Not a dialog (no focus trap). Radius 30. |
| `PortfolioLightbox` | 772 | `item`, `linkedService`, `onClose`, `onBookService`, `onViewAllServices`, `onReport` | linked / unlinked service | Close button lacks label (`:800-806`) |
| `ConfirmationDialog` | 873 | `open`, `title`, `description`, `confirmLabel`, `cancelLabel`, `destructive` | — | Built on BottomSheet. No reason field (admin needs one). |
| `OfflineNetworkBanner` | 919 | `onReconnect` | — | Warning tone |
| `AuthExpiredStateView` | 942 | `onReauthenticate`, `onDismiss` | — | OTP re-auth (Android) |
| `EmptyStateView` | 967 | `title`, `description`, `actionLabel`, `onAction` | animated sparkle | Arch illustration |
| `LoadingSkeletonView` | 989 | `label` | shimmer | Arch skeletons |
| `ErrorStateView` | 1006 | `onRetry` | — | Copy is booking-specific ("لم يتم خصم أو تكرار أي طلب حجز"); make the message a parameter |
| `RestrictedAccessView` | 1029 | `title`, `description`, `checklist[]`, primary/secondary actions | — | Permission-denied pattern. Reuse in admin. |

**Not present as components** (inline patterns only; build them as Flutter widgets):
- Text input / textarea / select: 88 `<input>`, 22 `<textarea>`, 24 `<select>` written inline, usually `min-h-[40-48px] rounded-xl bg-white|#F7F3EF border-[#DFD2CB]`
- Checkbox: 16 native checkboxes
- Toggle/switch: no `role="switch"`
- Avatar: `<img>` with `rounded-2xl` / `arch`
- Card: `p-4 rounded-2xl bg-white border`
- Data table (admin)
- Toast (in `App.tsx`)
- Tabs with underline (admin `AdminDashboardAndUsers.tsx:629-655`)

There are 0 `focus-visible` styles in `src/`, and `focus:outline-none` appears 3×, which removes focus indication.

### 5.2 App-shell parts (`App.tsx`)

| Part | Lines | Spec | Notes |
|---|---|---|---|
| Device frame | 403-405 | 393×852, radius 44, 8px `#221A20` border | Prototype only |
| Status bar | 408-429 | 28px high, plum bg, ivory 11px, time "10:42", signal/wifi/battery icons, flows-launcher pill | Flutter uses the real system status bar: `SystemUiOverlayStyle(statusBarColor: plum, light icons)` |
| Toasts | 431-453 | top-anchored, radius 16, 12px medium text; tones success `#2C6650` / warning `#94601E` / danger `#9B3737` / plum default | Not announced to screen readers. Flutter `SnackBar` (floating, top or bottom) + `SemanticsService.announce`. |
| Guided-flow strip | 455-478 | bronze-soft strip, 10-10.5px | Prototype only; remove |
| Bottom nav | 150-226 | 5 items, `min-h-54`, icon 17px, label 10.5px, active = plum gradient pill + champagne dot, hairline gold top, white/95 + blur | Has `aria-current` ✔. Label → 12sp. Ensure 48dp. |
| Bottom-nav items: Guest/Client | 155-161 | "اكتشفي" (Home), "بحث" (Search), "حجوزاتي" (Calendar), "المحفوظات" (Bookmark), "حسابي" (User) | — |
| Bottom-nav items: Makeup Artist | 163-169 | "نظرة عامة", "التقويم", "المعرض" (Image), "التعاونات" (Sparkles), "المزيد" (MoreHorizontal) | — |
| Bottom-nav items: Beauty Center | 171-177 | "نظرة عامة", "التقويم", "الفروع" (Building2), "التعاونات", "المزيد" | — |
| Bottom-nav items: Model | 178-184 | "الفرص" (Sparkles), "طلباتي" (FileCheck), "أعمالي" (Camera), "تعاوناتي" (Calendar), "ملفي" (User) | — |
| Android back | 391-400, 574-588 | Pops the screen stack; onboarding goes back a stage; **no-op at root** | Flutter: `PopScope` that pops nested navigators, switches to the first tab, then lets the system exit. Must not swallow back silently. |
| Workspace header | 785-857 | 56px `#221A20`, tabs: overview / Android / admin / roadmap (NOT V1) | Prototype only. The admin and roadmap must not be in the APK (FR-SC01, PRD §14). |

---

## 6. Iconography

- Library: **lucide-react**, 82 distinct icons across `src/` (43 in admin).
- Full list: Activity, AlertCircle, AlertOctagon, AlertTriangle, ArrowLeft, ArrowRight, Award, Ban, BarChart3, BatteryCharging, Bell, Bookmark, BookOpen, Box, Building2, Calendar, Camera, Check, CheckCircle2, ChevronLeft, ChevronRight, Clock, Compass, Copy, CreditCard, Database, Edit3, ExternalLink, Eye, EyeOff, FileCheck, FileCheck2, FileText, Flag, Gift, GitBranch, Heart, HelpCircle, Home, Image, Info, KeyRound, Layers, LayoutDashboard, Link2, Loader2, Lock, LockOpen, LogOut, MapPin, Megaphone, MessageCircle, Minus, Monitor, MoreHorizontal, Palette, PhoneCall, Play, Plus, RefreshCw, Search, Send, Share2, Shield, ShieldAlert, ShieldCheck, Signal, Sliders, SlidersHorizontal, Smartphone, Sparkles, Star, SwitchCamera, Tag, TrendingUp, Upload, User, UserPlus, Users, Wifi, WifiOff, X.
- Style: outline, stroke 1.6-1.9 (`App.tsx:210`, `DesignSystem.tsx:242,278,310`), sizes 12-20px (`w-3`…`w-5`). The custom four-point `Sparkle` SVG is a brand glyph (`DesignSystem.tsx:98-112`).
- RTL: directional icons are already mirrored by intent (back = `ArrowRight`, `DesignSystem.tsx:242`; "more" = `ChevronLeft`, `:268`). In Flutter, use `Directionality`-aware icons or `matchTextDirection: true` for chevrons and arrows.
- Flutter recommendation (no licensing assumed):
  - **Option A:** a Lucide Flutter port package (for example `lucide_icons` / `lucide_icons_flutter`). Verify the package licence and that Lucide's upstream licence covers your use before adopting it.
  - **Option B:** export the ~50 icons the V1 app actually needs as SVGs into an internal icon font or `flutter_svg` set, with a fixed stroke width.
  - In both cases, keep `Sparkle` as a custom asset. Wrap every icon in an `AppIcon(name, semanticLabel)` widget so that icon-only buttons always have a label.
  - Drop prototype-only icons (Monitor, Signal, Wifi, BatteryCharging, Play, GitBranch) and any Commerce icons (Box, CreditCard) from V1.

---

## 7. Recommended Flutter `ThemeData` / `ThemeExtension` mapping

`ColorScheme.light` + `BeautyTokens extends ThemeExtension<BeautyTokens>` + `BeautyMotion` + `BeautyRadii`. Values marked † are accessibility fixes; the original value is kept in the "Prototype" column.

| Token name | Value | Prototype | Flutter usage |
|---|---|---|---|
| `colorScheme.primary` | `#2B2028` | plum | Primary buttons, active nav pill, selected chip |
| `colorScheme.onPrimary` | `#F7F3EF` | ivory | Text/icons on plum |
| `colorScheme.primaryContainer` | `#3D2E39` | plum-soft | Gradient start, pressed |
| `colorScheme.secondary` | `#86604A` † | `#AA8065` | Secondary filled button (white text 5.55:1) |
| `colorScheme.onSecondary` | `#FFFFFF` | white | — |
| `colorScheme.secondaryContainer` | `#F4ECE5` | bronze-soft | Soft selected surface, accent badge bg |
| `colorScheme.onSecondaryContainer` | `#86604A` † | `#AA8065` | Text on bronze-soft (4.75:1) |
| `colorScheme.tertiary` | `#8D545A` | rose-strong | Rose badges, notification count bg (white 5.92:1) |
| `colorScheme.tertiaryContainer` | `#F3E7E8` | rose-soft | Rose badge bg |
| `colorScheme.surface` | `#F7F3EF` | ivory | Scaffold/app background |
| `colorScheme.surfaceContainerLowest` | `#FFFFFF` | white | Cards, inputs |
| `colorScheme.surfaceContainer` | `#EDE5E0` | nude-light | Segmented track, neutral chips |
| `colorScheme.onSurface` | `#262124` | charcoal | Body text (14.35:1) |
| `colorScheme.onSurfaceVariant` | `#6E6268` | muted | Secondary text (5.27:1 on ivory; avoid on `#DFD2CB`) |
| `colorScheme.outline` | `#8F8288` † | `#DFD2CB` | Input borders, outline button (≥3:1) |
| `colorScheme.outlineVariant` | `#DFD2CB` | nude | Decorative dividers, card borders |
| `colorScheme.error` / `errorContainer` | `#9B3737` / `#FAEDED` | danger | Destructive, error states |
| `colorScheme.scrim` | `#262124` @ 50% | `bg-[#262124]/50` | Sheet/dialog scrim |
| `BeautyTokens.success` / `successContainer` | `#2C6650` / `#E9F3EE` | success | Status pills, success toast |
| `BeautyTokens.warning` / `warningContainer` | `#94601E` / `#FAF1E4` | warning | Pending pills, warning toast |
| `BeautyTokens.bronze` (decorative) | `#AA8065` | bronze | Icons ≥ 24px, sparkle, hairlines; **not for small text** |
| `BeautyTokens.bronzeText` | `#86604A` † | `#AA8065` | Eyebrows, captions, links on light |
| `BeautyTokens.champagne` | `#E8CDB8` | champagne | Text/accents on plum (10.34:1) |
| `BeautyTokens.foilStops` | `[#AA8065, #E8CDB8, #B88489, #F3DCCB, #AA8065]` @ `[0,.28,.52,.72,1]` | foil | `ShaderMask` on wordmark only (decorative, large) |
| `BeautyTokens.hairlineGradient` | `[transparent, #AA8065, #E8CDB8, #AA8065, transparent]` | hairline | 1px dividers |
| `BeautyTokens.plumDeep` | `#221A20` | deep plum | Splash/login background, lightbox |
| `BeautyTokens.placeholder` | `#74686E` † | muted @75% | `InputDecoration.hintStyle` |
| `BeautyTokens.disabledBg` / `disabledFg` | `#E9DFD9` / `#857A7F` † | nude/60 + muted/60 | Disabled buttons (3.15:1 vs prototype 2.24:1; disabled controls are exempt, but this stays legible) |
| `BeautyTokens.grainOpacity` | 0.07 | `.grain` | Overlay image opacity |
| `BeautyRadii.sm/md/lg/xl/sheet/pill` | 8 / 12 / 16 / 24 / 30 / 999 | rounded-lg/xl/2xl/3xl, sheet, full | `BorderRadius` constants |
| `BeautyRadii.arch` / `archSm` | top = full, bottom 22 / 14 | `.arch` / `.arch-sm` | `ArchClipper` for imagery |
| `BeautyElevation.e1/e2/e3` | `0 2 8 @8%` / `0 8 20 @22%` / `0 12 30 @25%` (plum) | shadows above | `BoxShadow` lists |
| `BeautySpacing` | 2, 4, 6, 8, 10, 12, 14, 16, 20, 24, 32 | Tailwind 0.5-8 | `EdgeInsets`, `Gap` |
| `textTheme` | §2.4 scale; min 12sp labels, 14sp body | 9.5-42px (31 sizes) | `ThemeData.textTheme` with `fontFamily: 'IBMPlexSansArabic'`, headings `Amiri` |
| `BeautyTypography.wordmark` | Cormorant Garamond 600, letterSpacing 0.22em | `font-wordmark` | Latin wordmark only |
| `BeautyMotion.fast/base/screen/sheet/enter` | 200 / 350 / 380 / 420 / 700 ms | §4 | `AnimationController`, page transitions |
| `BeautyMotion.easeStandard` / `easeEmphasized` | `Cubic(0.2,0.7,0.2,1)` / `Cubic(0.2,0.8,0.2,1)` | §4 | Curves |
| `BeautyMotion.reduce` | honor `MediaQuery.disableAnimations` → 0ms, no Ken-Burns/foil/sparkle/shimmer (use static placeholder) | `index.css:253-264` (partial) | Global guard |
| `minTouchTarget` | 48dp | buttons 40-48px, chips 36px, icon buttons 40px | `MaterialTapTargetSize.padded`, `ButtonStyle.minimumSize` |
| `focusRing` | 2dp `#86604A` outline + 2dp offset | none (0 `focus-visible`) | `FocusableActionDetector` / `ButtonStyle.side` on focus (keyboard/TalkBack) |

**Status-enum alignment to do while porting badges:**
- Deposit: add `INSTRUCTIONS_SHOWN`, `FAILED_OR_DISPUTED`, `REFUNDED`.
- Agreement: add `READY_TO_CONFIRM`.
- Deliverable: add `DISPUTED`, `WAIVED`.
- Payment: replace with the canonical 7-value dictionary.
- Booking origin: remove `RETURNING_CLIENT`, add `UNKNOWN`, and show `customer_relationship` as its own chip.
- Model eligibility: switch to `PENDING_REVIEW / ADDITIONAL_EVIDENCE_REQUIRED / ELIGIBLE / INELIGIBLE`.
- Subscription: hide paid states while `PAID_SUBSCRIPTIONS` = OFF.
