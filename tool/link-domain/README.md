# Link Domain Setup (Android App Links)

1. Copy `assetlinks.template.json` to `https://<LINK_DOMAIN>/.well-known/assetlinks.json`
   with `Content-Type: application/json` and HTTP 200 (no redirects).
2. Replace `package_name` and `sha256_cert_fingerprints` with the signing certificate
   of the staging/production Android app.
3. Serve fallback web pages for `/b/*`, `/l/*`, `/m/*`, `/c/*` that redirect to the
   Play Store or show an "Android only" notice (no private model/casting data).
4. Verify on a connected staging device:

```bash
adb shell pm get-app-links com.example.beauty.staging
adb shell am start -W -a android.intent.action.VIEW \
  -d "https://<LINK_DOMAIN>/b/<48-hex-token>" com.example.beauty.staging
```

Note: Final production domain selection and verification remain gated on `OD-05`.
