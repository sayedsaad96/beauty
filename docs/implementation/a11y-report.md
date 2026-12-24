# Accessibility & RTL Audit Report (M10-05)

Requirement: **NFR-08**, reference: `docs/design/design-system.md`.

## Automated Audit Results

### Flutter (`test/a11y/a11y_guideline_test.dart`)
Audited at `390×844` Arabic RTL (`TextDirection.rtl`), checking `androidTapTargetGuideline` (48dp), `labeledTapTargetGuideline`, and zero layout overflow exceptions at **200% text scale**:
- `WelcomeScreen` — PASS
- `AccountHubScreen` — PASS
- `SafetyCenterScreen` — PASS
- `PreferencesScreen` — PASS
- `NotificationsInboxScreen` — PASS (after fix below)
- `BusinessCalendarScreen` — PASS (after fix below)
- Combined run (`a11y_guideline_test.dart`, `business_calendar_screen_test.dart`, `notifications_inbox_test.dart`): **9/9 passed**, `flutter analyze` **0 issues**.

### Issues Found & Fixed
1. **`NotificationsInboxScreen`** (`lib/features/notifications/presentation/notifications_inbox_screen.dart`): `"تحديد الكل كمقروء"` action button inside `AppTopBar` overflowed by `118px` at `200%` text scale on `390px` width. Moved into body header below description (`Align` + `AppButton`).
2. **`BusinessCalendarScreen`** (`lib/features/calendar/presentation/business_calendar_screen.dart`): fixed `66×66` day-strip boxes overflowed vertically at `200%` text scale. Replaced with `ConstrainedBox(minWidth: 66, minHeight: 66)` inside horizontal `SingleChildScrollView`.

### Admin Web (`admin/e2e/a11y.spec.ts` — Chrome Playwright)
- `dir="rtl"`, `lang="ar"`, single visible `<h1>`, zero unlabeled visible inputs/selects/textareas, zero unnamed visible buttons, zero horizontal overflow at `390px`, landmark `<main>` visible: **2/2 passed** (`3.0s`).

## Residual Notes & Contrast
- From `M0-11` token audit: every text pair is ≥ 4.5:1 and `outline` is ≥ 3:1 on `surface`, `surfaceCard`, and `surfaceAccent`; keep input borders/outline buttons off `surfaceMuted` (`2.95:1`).
- Manual **TalkBack** pass on staging Android device remains due before G4:
  - [ ] Book from look (guest OTP flow)
  - [ ] Manual WhatsApp booking
  - [ ] Model apply & confirm agreement
  - [ ] Report abuse / home-visit safety shortcut
