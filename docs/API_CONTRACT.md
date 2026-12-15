# API Contract (app view)

> **Source of truth:** the Laravel repo `akashramolia/billing_gst_web_api` (its API docs).
> This file records what the app expects so both sides stay aligned. When the web repo's docs
> are published, update this file to match them and link the exact section.
> Status: **agreed with the web/API docs thread on 15 Dec 2026** (full endpoint list will live in
> `billing_gst_web_api/docs/modules/22-rest-api.md`). Re-check that file before coding each module.

## 1. Basics

| Item | Convention |
|---|---|
| Base URL | `https://aristo.org.in/billing/api/v1` (prod) |
| Format | JSON, `Accept: application/json`, UTF-8 |
| Auth | Laravel Sanctum personal access token: `Authorization: Bearer <token>` |
| Company scope | Nested path `/companies/{companyId}/...` |
| Financial year | Query `?fy=2026-27` (or `financial_year_id`), defaults to company's current FY |
| IDs | integers |
| Money | decimal **strings**, 2 dp (`"1180.00"`) |
| Quantity | decimal strings, up to 3 dp |
| Dates | `YYYY-MM-DD`; timestamps ISO-8601 UTC |
| Pagination | `?page=1&per_page=25`; `meta: {current_page, per_page, total, last_page}` |
| Search / sort | `?search=abc&sort=-date` |

## 2. Response shapes

```json
// success (single)
{ "data": { ... } }
// success (list)
{ "data": [ ... ], "meta": { "current_page": 1, "per_page": 25, "total": 120, "last_page": 5 } }
// validation error 422 (Laravel default)
{ "message": "The given data was invalid.", "errors": { "gstin": ["Invalid GSTIN."] } }
```
Domain errors also carry a machine `code`, e.g. `UNBALANCED_VOUCHER`, `FY_LOCKED`,
`LEDGER_IN_USE`, `PLAN_LIMIT`. The app maps known codes to friendly messages.
Status codes used by the app: 200, 201, 204, 401 (logout), 403 (plan limit / forbidden),
404 (also returned for another account's company), 409 (conflict, e.g. ledger in use, duplicate number), 422, 429 (rate limit), 5xx.

## 3. Endpoints the app needs (v1)

### Auth & account
| Method | Path | Notes |
|---|---|---|
| POST | `/auth/register` | name, email, password, password_confirmation |
| POST | `/auth/login` | email, password, device_name → `{token, user}` |
| POST | `/auth/logout` | revoke current token |
| POST | `/auth/forgot-password` | email |
| GET | `/auth/me` | user + `plan` limits + companies summary |
| PUT | `/auth/profile`, `/auth/password` | profile & change password |
| DELETE | `/auth/account` | account deletion (required by Apple) |

### Lookups (global, cacheable)
`GET /states`, `/units`, `/gst-rates`, `/invoice-templates` (global, no company)

### Company-scoped (`/companies/{c}`)
| Resource | Paths |
|---|---|
| Companies | `GET/POST /companies`, `GET/PUT/DELETE /companies/{c}`, `POST /companies/{c}/logo` |
| Financial years | `GET/POST /companies/{c}/financial-years` |
| Dashboard | `GET /companies/{c}/dashboard?fy=` |
| Groups | `/groups` CRUD (+ `can_delete`) |
| Ledgers | `/ledgers` CRUD, `GET /ledgers/{id}/transactions` |
| Clients | `/clients` CRUD (a view over ledgers with party_type=customer; client id = ledger id), `GET /clients/{id}/sales`, `/clients/{id}/outstanding` |
| Suppliers | `/suppliers` CRUD (view over ledgers, party_type=supplier), `GET /suppliers/{id}/purchases`, `/suppliers/{id}/outstanding` |
| Categories | `/categories` CRUD |
| Products | `/products` CRUD, `GET /products/{id}/stock` |
| Sales invoices | `/sales-invoices` CRUD (PUT = edit), `POST /sales-invoices/calculate`, `POST /{id}/cancel`, `POST /{id}/duplicate`, `GET /{id}/pdf?format=` , `GET /sales-invoices/next-number` |
| Purchases | `/purchases` CRUD, `POST /purchases/calculate`, `POST /{id}/cancel` |
| Payments / Receipts | `/payments`, `/receipts` CRUD + cancel + `GET /{id}/pdf`; `GET /parties/{ledger}/open-bills` for bill-wise adjustment |
| Journals | `/journals` CRUD + cancel |
| Credit / Debit notes | `/credit-notes`, `/debit-notes` CRUD + cancel + pdf |
| Reports | `GET /reports` (list with filter metadata), `GET /reports/{key}?from=&to=&month=&ledger_id=&group_id=&party_id=&product_id=&category_id=&export=pdf|xlsx` |
| All vouchers | `GET /vouchers?type=` (combined list, Day Book style) |
| Share link | `POST /{voucher-resource}/{id}/share-link` → temporary public PDF URL (for WhatsApp text share) |
| Settings | `GET/PUT /settings` (numbering series, invoice format, round-off, GST config, terms) |
| Import | `POST /imports` (Tally XML / Excel), `GET /imports/{id}` status |
| Audit | `GET /audit-logs?entity=&id=` (voucher history) |

## 3a. Voucher semantics agreed with web repo

- Per-type resources: `/sales-invoices`, `/purchases`, `/receipts`, `/payments`, `/journals`,
  `/credit-notes`, `/debit-notes`. Item vouchers have `POST /calculate`.
- **Idempotency:** every create sends a `client_uuid` (UUID v4 generated when the form opens).
  Replaying the same `client_uuid` returns the existing voucher with 200, so a retry after a
  timeout never creates a duplicate.
- **Duplicate** (`POST /{id}/duplicate`) returns a pre-filled payload, *not saved*; the app opens
  it in a new form.
- **Cancel** (`POST /{id}/cancel`): voucher status becomes `cancelled`; its postings and stock
  movements stop counting; the number is never reused; audit is kept. No separate reversal
  voucher is created (Tally style — pending Akash's confirmation).

## 4. Report keys (proposal)

Billing: `sales-register`, `monthly-sales-summary`, `gst-rate-summary`, `quantity-sold`,
`current-stock`, `stock-register`, `purchase-register`, `customer-outstanding`,
`supplier-outstanding`, `profit-loss-summary`.
Accounting: `day-book`, `cash-book`, `bank-book`, `ledger-book`, `group-summary`,
`trial-balance`, `profit-loss`, `balance-sheet`, `receivable-outstanding`, `payable-outstanding`,
`bill-wise-outstanding`, `voucher-register`, `journal-register`, `payment-register`,
`receipt-register`, `credit-note-register`, `debit-note-register`, `gst-input`, `gst-output`,
`cash-flow`.

Report JSON proposal: `{ data: { columns: [{key,label,type}], rows: [...], totals: {...} }, meta }`
so one generic report screen renders all reports.

## 5. Requested / open items

| # | Item | Status |
|---|---|---|
| 1 | Confirm all conventions above with web repo API docs | Open |
| 2 | Account deletion endpoint (App Store requirement) | Open |
| 3 | Generic report metadata format (§4) | Open |
| 4 | Staging base URL + test account | Open |
