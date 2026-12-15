# SECURITY — Flutter App

Financial and tax data of businesses is sensitive. These controls are mandatory.

## 1. Authentication & session

- Login with **email + password** → API returns a Laravel Sanctum personal access token.
- Token stored **only** in `flutter_secure_storage` (Android Keystore / iOS Keychain,
  `first_unlock_this_device` accessibility). Never in SharedPreferences, logs or files.
- Password is never stored on device. "Remember me" = keep token, not password.
- Every request sends `Authorization: Bearer <token>` over HTTPS.
- On **401**: wipe token + in-memory data, go to Login with "Session expired".
- **Logout** calls `POST /auth/logout` (revokes token server-side) then wipes local state,
  temp PDF/XLSX files and caches.
- Password rules shown in UI must match server (min 8 chars, letters + numbers — confirm with web repo).
- Forgot password: email link flow handled by server; app only submits email.
- Optional (P1): app lock with device biometrics / PIN (`local_auth`) after N minutes in background.

## 2. Transport

- HTTPS only. Android: `usesCleartextTraffic=false` + network security config. iOS: ATS on.
- No self-signed cert bypasses, no `badCertificateCallback` returning true — ever.
- Certificate pinning: not in v1 (shared hosting certificates rotate); revisit later.

## 3. Data on device

- v1 is online-only: business data lives in memory only (Riverpod state).
- Downloaded PDFs/XLSX go to the app's temp/cache directory and are deleted on logout and
  on app start if older than 24 h. Exports the user explicitly saves are the user's choice.
- No screenshots restriction in v1 (users share invoices); revisit if required.
- Clear clipboard is not needed; do not auto-copy sensitive data.

## 4. Multi-tenancy (defence in depth)

- The server enforces subscriber/company isolation. The app must still:
  - send company ID only from `AppContextController` (never from user-typed input),
  - clear all company-scoped caches when switching company or logging out,
  - never cache data across accounts.

## 5. Input validation

- Validate on the client for UX (GSTIN checksum, PAN, mobile, pincode, IFSC, email, amounts ≥ 0,
  quantity > 0), but **always** rely on server validation; show 422 errors per field.
- Uploaded files (logo, Excel import): check extension + size before upload
  (logo ≤ 1 MB, PNG/JPG; import ≤ 5 MB, XLSX/XML) — server re-validates.

## 6. Logging & privacy

- Release builds: no request/response body logging, no tokens, no PII in logs.
- Debug logging interceptor must redact `Authorization`, `password`, `token`.
- Crash reporting (if added later) must scrub PII; requires owner approval first.
- Privacy policy URL required for Play Store / App Store (owner to provide; tracked in TASKS).
- Play Store Data Safety + Apple privacy labels: declare email, business financial data,
  collected for app functionality, encrypted in transit, deletion on request.
- Account deletion: Apple requires in-app account deletion → `Settings > Delete account`
  calls API (endpoint required from web repo, tracked in TASKS).

## 7. Secrets & build

- No secrets in Git: keystore (`*.jks`, `key.properties`), Apple certificates, `.env`.
  `.gitignore` must list them.
- API base URL is not a secret; it comes from `--dart-define`.
- Release Android builds use R8 + `--obfuscate --split-debug-info`.
- Signing keys are held by Akash; Play App Signing enabled.

## 8. Dependencies

- Only packages from the approved list in `STANDARDS.md`; new ones need a note in TASKS.
- Run `flutter pub outdated` monthly; fix security advisories promptly.

## 9. Reporting

Security issues are reported privately to the project owner, not in public issues.
