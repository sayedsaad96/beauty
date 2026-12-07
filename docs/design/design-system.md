# Design System Specification — Flutter (Android) & Admin (Web)

**Status:** Binding. Derived from the Figma Make prototype (`figma-screens/design-system-extraction.md` has the evidence, frequencies and contrast calculations). Values marked † are accessibility corrections of the prototype value; everything else is the prototype value unchanged.

**Rule for every UI task:** use only tokens and components from `lib/design_system/` (Android) or `admin/src/design/` (Admin). No raw hex values, font sizes or durations in feature code. A lint/check in CI (`tool/ci/check_raw_styles`) flags `Color(0x…)`, `TextStyle(fontSize:` and `Duration(milliseconds:` outside `lib/design_system/`.

## 1. Color tokens

| Token | Value | Use |
|---|---|---|
| `primary` | `#2B2028` plum | primary buttons, active nav pill, selected tiles |
| `primaryContainer` | `#3D2E39` | gradient start, pressed |
| `plumDeep` | `#221A20` | splash, selfie overlay, lightbox, admin login |
| `onPrimary` | `#F7F3EF` | text on plum |
| `champagne` | `#E8CDB8` | accents/text on plum, nav active dot |
| `surface` | `#F7F3EF` ivory | scaffold background |
| `surfaceCard` | `#FFFFFF` | cards, inputs, sheets |
| `surfaceMuted` | `#EDE5E0` | segmented track, neutral chips |
| `surfaceAccent` | `#F4ECE5` | soft selected, accent badge bg |
| `onSurface` | `#262124` | body text |
| `onSurfaceVariant` | `#6E6268` | secondary text (never on `#DFD2CB`) |
| `bronze` | `#AA8065` | decorative only: icons ≥ 24dp, sparkle, hairline, large text ≥ 24sp |
| `bronzeText` † | `#86604A` | eyebrows, captions, links, text on `surfaceAccent` |
| `secondary` † | `#86604A` (gradient `#946B52`→`#805B46`) | secondary filled button with white text |
| `rose` | `#B88489` | foil stop, decorative |
| `roseStrong` | `#8D545A` | rose badge text; unread count fill with white text |
| `roseSoft` | `#F3E7E8` | rose badge bg |
| `divider` | `#DFD2CB` | decorative dividers, card borders |
| `outline` † | `#8F8288` | input borders, outline buttons (≥ 3:1) |
| `placeholder` † | `#74686E` | hint text |
| `success` / `successContainer` | `#2C6650` / `#E9F3EE` | verified, confirmed |
| `warning` / `warningContainer` | `#94601E` / `#FAF1E4` | pending, awaiting |
| `danger` / `dangerContainer` | `#9B3737` / `#FAEDED` | destructive, rejected, errors |
| `disabledBg` / `disabledFg` † | `#E9DFD9` / `#857A7F` | disabled controls |
| `scrim` | `#262124` @ 50% | sheets, dialogs |
| Gradients | foil `[#AA8065, #E8CDB8, #B88489, #F3DCCB, #AA8065]` @ `[0,.28,.52,.72,1]`; hairline `[transparent, #AA8065, #E8CDB8, #AA8065, transparent]`; primary button `#3D2E39 → #2B2028 55% → #221A20` @135°; light bloom radial `rgba(232,205,184,.35)` + `rgba(184,132,137,.22)` | wordmark (decorative), dividers, hero |

## 2. Typography

Bundled font assets (no runtime download): **IBM Plex Sans Arabic** (400/500/600/700), **Amiri** (400/700), **Cormorant Garamond** (600, Latin wordmark only). All three are distributed under the SIL Open Font License; the license files are committed next to the fonts (`assets/fonts/LICENSES/`).

| Style | Size sp / weight / line height | Family |
|---|---|---|
| `displaySmall` | 34 / 700 / 1.25 | Amiri |
| `headlineLarge` | 28 / 700 / 1.3 | Amiri |
| `headlineMedium` | 24 / 700 / 1.3 | Amiri |
| `headlineSmall` | 21 / 700 / 1.35 | Amiri |
| `titleLarge` | 18 / 600 / 1.4 | Plex |
| `titleMedium` | 16 / 600 / 1.45 | Plex |
| `titleSmall` | 14 / 600 / 1.45 | Plex |
| `bodyLarge` | 16 / 400 / 1.6 | Plex |
| `bodyMedium` | 14 / 400 / 1.6 | Plex |
| `bodySmall` | 13 / 400 / 1.55 | Plex |
| `labelLarge` | 14 / 500 / 1.3 | Plex (buttons) |
| `labelMedium` | 13 / 500 / 1.3 | Plex (chips, tabs) |
| `labelSmall` | 12 / 500 / 1.3 | Plex (badges, nav labels, timestamps) — **minimum size** |
| `wordmark` | 15 / 20 / 28, 600, letter-spacing 0.22em | Cormorant Garamond, Latin only |
| `mono` | 12–13 / 500 | platform mono (admin IDs) |

No letter-spacing on Arabic text. Text must remain usable at 200% system font scale (no clipped fixed-height text containers).

## 3. Spacing, radius, elevation

- Spacing scale: 2, 4, 6, 8, 10, 12, 14, 16, 20, 24, 32. Screen gutter 16; card padding 16 (Android), 20 (admin).
- Radius: `sm 8`, `md 12`, `lg 16` (buttons, cards), `xl 24` (hero cards), `sheet 30` (bottom sheet top), `pill 999`.
- Arch: top corners fully round (radius = width/2), bottom 22 (`arch`) / 14 (`archSm`) — `ArchClipper`, imagery only.
- Elevation (plum-tinted): `e1` `0 2 8 @8%` cards; `e2` `0 8 20 @22%` buttons/nav; `e3` `0 12 30 @25%` sheets/toasts/dialogs.
- Grain overlay 6–7% on hero/plum surfaces only; disabled on low-end devices.
- Touch targets ≥ 48dp everywhere (visual size may be smaller; hit area padded).

## 4. Motion

`fast 200ms`, `base 350ms`, `screen 380ms`, `sheet 420ms`, `enter 700ms` (+ stagger 80/160/260/380ms); curves `easeStandard = Cubic(0.2,0.7,0.2,1)`, `easeEmphasized = Cubic(0.2,0.8,0.2,1)`. Signature loops (Ken-Burns 18s, foil sweep 7s, sparkle 3.2s, shimmer 1.6s) are disabled when `MediaQuery.disableAnimations` is true or on the low-end device profile; then use static frames.

## 5. Component inventory (build once in `lib/design_system/components/`)

| Component | Variants / states | Figma source |
|---|---|---|
| `AppButton` | primary (gradient), secondary, outline, nude, destructive, ghost; md 48 / sm 40 visual (48 hit); loading; disabled; focus ring | `DesignSystem.tsx:160` |
| `AppTextField`, `AppTextArea`, `AppSelect`, `AppCheckbox`, `AppSwitch`, `PhoneField` (+20, LTR), `OtpField` | label always visible, helper, error, disabled | inline patterns |
| `FilterChip`, `ChoiceTile` (dark selected), `SegmentedTabs`, `DatePill`, `TimeSlotChip` (unavailable = strikethrough) | selected/unselected/disabled | `:348`, `:366`, ClientScreens wizard |
| `StatusPill` + typed wrappers: `BookingStatusPill`, `DepositStatusPill`, `AgreementStatusPill`, `SessionStatusPill`, `FulfillmentStatusPill`, `PaymentStatusPill`, `DeliverableStatusPill`, `DisputeStatusPill`, `CastingStatusPill` (with derived "filled"), `ApplicationStatusPill`, `EligibilityPill`, `GrantStatusPill`, `OriginChip`, `RelationshipChip` | canonical enums only, Arabic labels from ARB, `unknown` fallback | `:400-700` |
| `TrustBadge` (+ explanation sheet) | phone verified, photo verified, photo pending, professional access | `:515`, OnboardingAuth `:1792` |
| `AppCard`, `HeroCard` (dark, grain, bloom), `ConversionCard` (linked service), `BrandCard`, `LookTile` (staggered grid), `StatTile`, `QuickActionTile` | — | Client/Business screens |
| `AppTopBar` (back = RTL-correct, transparent over imagery), `BottomNavShell` (5 items per role, plum pill + champagne dot, hairline) | — | `:203`, `App.tsx:150` |
| `AppBottomSheet` (title + subtitle header), `ConfirmDialog` (+ reason field variant), `Lightbox` | focus trap, back closes | `:725`, `:873`, `:772` |
| `AsyncStateView`: `LoadingSkeleton` (arch shimmer), `EmptyState` (arch + sparkle), `ErrorState` (message param, retry), `OfflineBanner`, `AuthExpiredView`, `RestrictedView` (permission denied / not allowed / sign-in) | — | `:919-1084` |
| `StickyActionBar` (price + CTA, gesture insets) | — | ClientScreens `:1117` |
| `StepperBars` (n steps) | — | ClientScreens `:2084` |
| `BranchSelector` (shared) | — | ClientScreens `:979` |
| `Wordmark` (temporary Latin name from the l10n key `wordmark`; sizes sm/md/lg; optional foil), `Sparkle`, `HairlineGold`, `Ornament`, `ArchImage` | decorative = excluded from semantics | `:58-121` |
| `AppToast` | success / warning / danger / neutral; announced to TalkBack | `App.tsx:432` |
| `MoneyText`, `DateTimeText` (branch timezone), `PhoneText` (masked variants) | — | ADR-27, ADR-32 |
| `AppIcon(name, semanticLabel)` over Lucide (`lucide_icons_flutter`, regular weight, as in the prototype); `*Dir` variants with `matchTextDirection` for arrows/chevrons | — | §6 extraction |

## 6. Admin (web) mapping

Same tokens exported as CSS variables in `admin/src/design/tokens.css` and a Tailwind theme; px instead of sp; min 12px metadata, 14px table/body text; sidebar plum with ivory text; active nav = ivory on plum-soft (not white on bronze); data tables with `aria-sort`; dialogs with focus trap; page templates mirror `AsyncStateView`.
