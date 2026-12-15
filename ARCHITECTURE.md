# ARCHITECTURE — Aristo: Billing & GST (Flutter App)

## 1. System context

```
 ┌────────────────────┐      HTTPS / JSON (Bearer token)      ┌──────────────────────────────┐
 │ Flutter App        │ ────────────────────────────────────▶ │ Laravel API (billing_gst_     │
 │ Android + iOS      │ ◀──────────────────────────────────── │ web_api) aristo.org.in/       │
 │ (this repo)        │      PDF / XLSX binary downloads      │ billing/api/v1               │
 └────────────────────┘                                       │  ├─ Sanctum auth             │
                                                              │  ├─ GST + accounting engine  │
 ┌────────────────────┐                                       │  ├─ PDF / XLSX generation    │
 │ Web customer panel │ ── same API / same DB ──────────────▶ │  └─ MySQL (Hostinger)        │
 │ (Laravel, web repo)│                                       └──────────────────────────────┘
 └────────────────────┘
```

- **SaaS:** many subscribers (businesses). Each subscriber has 1..N companies. Data is isolated
  per subscriber and per company on the server.
- **Admin panel** (SaaS owner) is web-only and is not part of this app.
- **Hosting:** Hostinger shared hosting, backend lives under `aristo.org.in/billing`.
  The app only knows the base URL; it has no direct DB access.
- **No Firebase in v1.** Push notifications, crash reporting etc. are later decisions.

## 2. Key architecture decisions

| # | Decision | Reason |
|---|---|---|
| AD-1 | Online-only v1; server is the source of truth | Launch by 22 Dec 2026; avoids sync conflicts in accounting data |
| AD-2 | Feature-first + layered (data / domain / presentation) | Modules map 1:1 to client spec and to `docs/modules` |
| AD-3 | Riverpod for state + DI | Testable, compile-safe, no BuildContext coupling |
| AD-4 | Repository interfaces in `domain/` | Lets us add offline SQLite (drift) later without touching UI |
| AD-5 | PDFs & XLSX generated **by the server** | One implementation for web + app; identical invoice formats |
| AD-6 | Local GST *preview* calculator mirrors server rules, server result wins | Instant feedback while typing invoice lines; accuracy guaranteed by server |
| AD-7 | `Decimal` for all money | Avoid floating point errors in tax math |
| AD-8 | Flavors via `--dart-define` (`dev`, `staging`, `prod`) | Separate API URLs, app names and bundle IDs |

## 3. Layers

```
presentation  (Screens, Widgets, Controllers = Riverpod Notifiers)
     │  reads providers, calls controller methods
domain        (Entities, Repository interfaces, Use-cases for multi-step logic)
     │  implemented by
data          (DTOs ↔ Entities mappers, RemoteDataSource (Dio), RepositoryImpl)
     │
core/network  (ApiClient: Dio + interceptors) ──▶ Laravel REST API
```

Rules:
- Presentation never imports `data/`. It depends on `domain/` + providers.
- Repositories return `Result<T>` (success / `AppFailure`) — no raw Dio exceptions leak upward.
- Entities are immutable (`freezed`).

## 4. Cross-cutting components (`lib/core`)

| Component | Responsibility |
|---|---|
| `ApiClient` | Dio instance, base URL per flavor, timeouts (connect 15 s, receive 60 s for exports) |
| `AuthInterceptor` | Adds `Authorization: Bearer <token>`; on 401 clears session and routes to Login |
| `ErrorMapper` | Maps HTTP status + Laravel error body to `AppFailure` (network, validation{fieldErrors}, unauthorized, forbidden, notFound, conflict, rateLimited, server) |
| `SessionController` | Holds user, plan limits, token state; bootstraps via `GET /auth/me` |
| `AppContextController` | Active company + active financial year; persisted (id only) in prefs; changing it invalidates all company-scoped providers |
| `GstPreviewCalculator` | Pure Dart port of `docs/GST_AND_ACCOUNTING_RULES.md`; shared test vectors |
| `FileService` | Downloads PDF/XLSX to temp dir, opens/prints/shares (WhatsApp via share sheet) |
| `Validators` | GSTIN (format + checksum), PAN, mobile (10 digits, India), pincode (6 digits), IFSC, email |
| `MasterDataCache` | Caches rarely-changing lists (states, units, GST rates, groups) for the session |

## 5. Navigation map (go_router)

```
/splash → /login | /register | /forgot-password
/select-company  (after login if >1 company or none active)
/ (shell with bottom nav / rail)
  /dashboard
  /masters
     /companies, /companies/:id
     /clients, /clients/:id, /clients/:id/edit
     /suppliers ...  /products ...  /groups ...  /ledgers ...
  /vouchers
     /sales-invoices, /sales-invoices/new, /sales-invoices/:id
     /purchases ...  /payments ...  /receipts ...  /journals ...
     /credit-notes ...  /debit-notes ...
  /reports
     /reports/:reportKey   (generic report viewer with filters + export)
  /settings
     /settings/financial-year, /settings/numbering, /settings/invoice-format,
     /settings/gst, /settings/import, /settings/profile, /settings/about
```

Guards: unauthenticated → `/login`; authenticated but no active company → `/select-company`
(or company create wizard if none exist).

## 6. Data flow examples

**Create sales invoice**
1. Form loads: client list (search), products (search), next number preview, company state.
2. On each line change → `GstPreviewCalculator` updates taxable/CGST/SGST/IGST/round-off/total.
3. Save → `POST /companies/{c}/sales-invoices` → server validates, numbers, posts ledger
   entries, reduces stock (FIFO) → returns saved invoice.
4. App replaces preview with server values; if they differ, server values are shown (and the
   difference is logged in debug as a calculator bug).
5. Actions: View PDF / Share (WhatsApp) / Print / Duplicate / Cancel.

**Reports**
Generic `ReportScreen(reportKey)`: filter bar (date range, month, FY, ledger, group, party,
product, category) → `GET /companies/{c}/reports/{key}?…` → table/summary rendering driven by
the column metadata the API returns → Export PDF/XLSX → `FileService`.

## 7. Environments & build

| Flavor | API base URL | App name | Bundle / Application ID |
|---|---|---|---|
| dev | `https://aristo.org.in/billing-dev/api/v1` (TBC) or local | Aristo Dev | `billing.aristo.org.dev` |
| staging | TBC by web repo | Aristo Staging | `billing.aristo.org.stg` |
| prod | `https://aristo.org.in/billing/api/v1` | Aristo: Billing & GST | `billing.aristo.org` |

Package / bundle ID `billing.aristo.org` confirmed by Akash (15 Dec 2026); it cannot be changed after the first store upload.

Build commands (once code exists):
```
flutter run --dart-define=FLAVOR=dev
flutter build appbundle --release --dart-define=FLAVOR=prod
flutter build ipa --release --dart-define=FLAVOR=prod
```

## 8. Future: offline mode (not v1)

Add `drift` local DB per company, `LocalDataSource` per repository, outbox table for pending
writes, server-issued numbers assigned on sync (draft numbers locally), conflict policy
"server wins + user review". Repository interfaces (AD-4) mean UI code does not change.

## 9. Related docs

- API conventions: `docs/API_CONTRACT.md` (web repo is the source of truth)
- GST & accounting math: `docs/GST_AND_ACCOUNTING_RULES.md`
- Module behaviour: `docs/modules/`
