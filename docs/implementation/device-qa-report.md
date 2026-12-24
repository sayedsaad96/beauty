# Low-Bandwidth & Low-End Device QA Report (M10-06)

Requirement: **NFR-13**.

## Implemented Runtime Profile (`lib/core/perf/device_profile.dart`)
- `DevicePerformanceProfile.lowEnd()` activates when `totalRamMb <= 3072` or system `disableAnimations` is true:
  - Disables decorative Ken-Burns, grain overlay, and backdrop blur effects.
  - Tightens `ImageCache` limits to **60 entries / 24 MiB** (vs **200 entries / 64 MiB** standard).
- `ImageCompressor` (`M2-12`) strips EXIF, caps full uploads at `2048px`, and thumbnails at `480px`.

## Offline & Throttled Network Coverage Matrix

| Flow | Offline / 2G–3G handling | Staging device QA |
|---|---|---|
| Guest Home & Explore | `AsyncStateView` error/retry states; cached public flags/config (10 min TTL) | _pending staging emulator_ |
| Booking wizard & OTP | Draft persisted locally (`BookingDraftStore`) with stable `intentId`; offline submit blocked clearly | _pending staging emulator_ |
| Portfolio upload | `ImageCompressor` reduces payload before `media.requestUpload`; retry reuses `intentId` | _pending staging emulator_ |
| Business calendar & actions | Explicit error/retry states; server idempotency prevents duplicate mutations on retry | _pending staging emulator_ |
| Notifications inbox | Works fully without FCM push enabled; Realtime reconnects on resume | _pending staging emulator_ |

## Split-ABI APK Size Capture Procedure (Staging Release Build)
```powershell
flutter build apk --release --split-per-abi --flavor staging --dart-define-from-file=env/staging.json
Get-ChildItem build/app/outputs/flutter-apk/app-staging-*-release.apk | Select-Object Name, Length
```
Record `armeabi-v7a` and `arm64-v8a` sizes and cold-start timings in `docs/implementation/go-no-go/<date>.md`.
