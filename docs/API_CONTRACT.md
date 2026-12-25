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
`LEDGER_IN_USE`, `NOT_AVAILABLE`. The app maps known codes to friendly messages.
Status codes used by the app: 200, 201, 204, 401 (logout), 403 (forbidden / not available),
404 (also returned for another account's company), 409 (conflict, e.g. ledger in use, duplicate number), 422, 429 (rate limit), 5xx.

## 3. Endpoints the app needs (v1)

### Auth & account
| Method | Path | Notes |
|---|---|---|
| POST | `/auth/register` | name, business_name, email, mobile, password, password_confirmation, device_name → `{token, user}` |
| POST | `/auth/login` | email, password, device_name → `{token, user}` |
| POST | `/auth/logout` | revoke current token |
| POST | `/auth/forgot-password` | email |
| GET | `/auth/me` | user + `unavailable` (feature keys whose screens are left out, no reason given) + companies summary; `is_owner`, `role {id, name}`, `permissions {area: [actions]}` |
| GET, POST | `/users` | owner only (T-201): `{id, name, email, mobile, is_owner, is_active, role, companies: [{id, name}]}`; POST `name, email, mobile, account_role_id, company_ids`: a new email gets a login ID and password by mail, a known one a mail that they were added (T-279) |
| PUT, DELETE | `/users/{id}` | `name, mobile, account_role_id, company_ids, is_active`; `POST /users/{id}/password-link` |
| GET, POST, PUT, DELETE | `/roles`, `/roles/{id}` | owner only: `name, permissions`; `meta.areas`; 422 `ROLE_IN_USE`. Other codes: 403 `ROLE_FORBIDDEN`, 404 `COMPANY_NOT_FOUND` (reload `/companies`), 403/401 `USER_INACTIVE` |
| PUT | `/auth/me`, `/auth/password` | profile & change password |
| POST | `/auth/reset-password`, `/auth/email/resend` | reset & verification |
| GET/DELETE | `/auth/devices[/{id}]` | logged-in devices (tokens) |
| POST | `/auth/delete-account` | password → account scheduled for deletion (30 days), tokens revoked |

### Lookups (global, cacheable)
`GET /states`, `/units`, `/gst-rates`, `/invoice-templates` (global, no company)

### GSTIN details (web T-222)
`GET /tools/fetch-gstin` → `{available}`. `POST /tools/fetch-gstin` `{gstin}` → `{gstin, name, legal_name,
trade_name, status, is_active, address, city, pincode, state_id, pan}`; 422 codes `GSTIN_NOT_FOUND`,
`GSTIN_LOOKUP_OFF`, `GSTIN_LOOKUP_UNAVAILABLE`, `GSTIN_LOOKUP_LIMIT` carry a message to show as is.

### Company-scoped (`/companies/{c}`)
| Resource | Paths |
|---|---|
| Companies | `GET/POST /companies`, `GET/PUT/DELETE /companies/{c}`, `POST /companies/{c}/logo`. List items carry `business_name` and `access {is_owner, role, permissions, unavailable}`: the user's rights in that company (T-279) |
| Financial years | `GET/POST /companies/{c}/financial-years` |
| Dashboard | `GET /companies/{c}/dashboard?fy=` |
| Groups | `/groups` CRUD (+ `can_delete`) |
| Ledgers | `/ledgers` CRUD, `GET /ledgers/{id}/statement` |
| Clients | `/clients` CRUD (a view over ledgers with party_type=customer; client id = ledger id), `GET /clients/{id}/history`, `/clients/{id}/outstanding` |
| Suppliers | `/suppliers` CRUD (view over ledgers, party_type=supplier), `GET /suppliers/{id}/history`, `/suppliers/{id}/outstanding` |
| Categories | `/categories` CRUD |
| Products | `/products` CRUD, `GET /products/{id}/stock-ledger` |
| Sales invoices | `/sales-invoices` list/create/show, PUT = edit, **no DELETE**; `POST /calculate`, `POST /{id}/cancel` `{reason}`, `POST /{id}/duplicate`, `GET /{id}/pdf?format=classic\|modern\|compact&copy=original\|duplicate\|triplicate`, `POST /{id}/share-link` |
| Voucher series | `GET/POST/PUT /voucher-series[/{id}]` (numbering; create bodies send `series_id`) |
| FY lock | `POST /financial-years/{fy}/lock`, `/unlock` |
| Stock | `GET /stock?as_of=` |
| Purchases | `/purchases` CRUD, `POST /purchases/calculate`, `POST /{id}/cancel` |
| Payments / Receipts | `/payments`, `/receipts` CRUD + cancel + `GET /{id}/pdf`; `GET /ledgers/{id}/outstanding-bills` for bill-wise adjustment |
| Journals | `/journals` CRUD + cancel |
| Credit / Debit notes | `/credit-notes`, `/debit-notes` CRUD + cancel + pdf; list filter `note_type=item\|financial` (with / without stock) |
| Reports | `GET /reports` (list with filter metadata), `GET /reports/{key}?from=&to=&month=&ledger_id=&group_id=&party_id=&product_id=&category_id=&export=pdf|xlsx` |
| P&L / Balance Sheet formats (T-142) | `profit-loss`, `pl-summary`, `balance-sheet` take `style=tally\|miracle`, `detail=detailed\|condensed`, `layout=horizontal\|vertical`, `scale=none\|thousands\|lakhs\|crores`, `expand`, `percent`, `show_zero`, `gross_profit`, `profit_to_capital` (0/1). `meta.statement` = `{kind, format, options, left_title, right_title, amount_label, scale_label, sections:[{title, left:[block], right:[block], left_total, right_total}]}`, block = `{name, kind, amount, percent?, total_label?, lines:[{name, amount, percent?, level, ledger_id?, is_group?}]}`. Web repo `docs/modules/22-rest-api.md` is the source of truth |
| All vouchers | `GET /vouchers?type=` (combined list, Day Book style) |
| Share link | `POST /{voucher-resource}/{id}/share-link` → temporary public PDF URL (for WhatsApp text share) |
| Settings | `GET/PUT /settings` (numbering series, invoice format, round-off, GST config, terms) |
| Import | `POST /imports` (Excel; or `type=sales_xml` with an `.xml` sales export: summary has `new_clients`, `new_products`, `preview[{row, ok, existing, number, date, party, party_status, items, file_total, total, status, notes}]`; commit → `created`, `skipped`, `already_in_books`, web T-217), `GET /imports/{id}` status |
| Tally export | `GET /exports/tally-sales?from=YYYY-MM-DD&to=YYYY-MM-DD&voucher_type=Sales` → XML file (UTF-16LE), posted sales invoices for Tally import; `422` when none in range, `to` < `from` or range > 400 days (web T-105, web PR #16) |
| Data Export Excel (T-280) | `GET /exports/excel?sheets[]=clients&sheets[]=entries&from&to` → XLSX, a sheet for each of `clients`, `suppliers`, `ledgers`, `account_groups`, `products`, `product_categories`, `entries`, `entry_items`; none = all; dates needed for the last two |
| XML of everything | `GET /exports/books-xml?from&to&types[]=sales&masters=1&openings=0&own_types=0` → XML file (UTF-16LE) with masters and entries of any kind; no `types[]` = masters only. `POST /imports` with `type=books_xml`, `.xml` file, `openings`: summary has `kinds[{kind, total, ready, existing, problems, left_out, amount}]`, `amount`, `left_out`, `new_ledgers`, `new_products`, `openings_in_file`, `preview[{row, kind, number, date, party, total, status, notes}]`; commit as usual (web T-272) |
| Audit | `GET /vouchers/{id}/history` and `GET /{ledgers|clients|suppliers|products|groups}/{id}/audit` → `[{event, event_label, user, at, summary, changes: [{field, label, from, to}]}]` newest first (web PR 24, T-140) |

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
  voucher is created (Tally style — confirmed by Akash 15 Dec).

## 4. Report keys (from web repo modules 16 & 17)

Billing: `sales-register`, `sales-register-customer`, `sales-register-product`,
`sales-summary-monthly`, `gst-rate-wise`, `hsn-summary`, `quantity-product`, `quantity-monthly`,
`quantity-category`, `quantity-total`, `stock-current`, `stock-register`, `purchase-register`,
`outstanding-customer`, `outstanding-supplier`, `pl-summary`.
Accounting: `day-book`, `cash-book`, `bank-book`, `ledger`, `group-summary`, `trial-balance`,
`profit-loss`, `balance-sheet`, `bill-wise`, `voucher-register`, `journal-register`,
`payment-register`, `receipt-register`, `credit-note-register`, `debit-note-register`,
`gst-input`, `gst-output`, `cash-flow`.
Filters: `from, to, fy, group_by, party_id, product_id, category_id, ledger_id, group_id, monthly, export=pdf|xlsx`.

Report JSON (live): `{ data: rows[], meta: { title, columns: [{key,label,type}], totals: {...}, summary: [{key,label,value,type,sub?}], row_count, filters } }`. `summary` (web PR 20) = up to 4 headline figures; first is the main one.
so one generic report screen renders all reports.

## 5. Requested / open items

| # | Item | Status |
|---|---|---|
| 1 | Confirm all conventions above with web repo API docs | Done 15 Dec (web PR #1, `docs/modules/22-rest-api.md`) |
| 2 | Account deletion endpoint | Done: `POST /auth/delete-account` + public page `/billing/delete-account` |
| 3 | Generic report metadata format (§4) | Open |
| 4 | Staging base URL + test account | Open |
| 5 | Privacy policy URL for store listings | Web repo serves a public privacy page under `/billing` |

Request bodies (sales invoice, receipt/payment with `lines[].allocations`, journal with
`lines[].dr_cr`) are defined in the web repo file; copy them into DTOs from there.

## Platform admin (`/admin/*`, agreed with web 16 Dec)

All `/admin` routes return 403 unless the user has `is_platform_admin` (also 403 for impersonation tokens). Source of truth: web `docs/modules/22-rest-api.md` § Admin. `/auth/me` and the login user carry
`is_platform_admin` (bool) and `impersonator` (`{id, name}` or null).

| Method | Path | Notes |
|---|---|---|
| GET | `/admin/stats` | `{tiles: [{key, label, value}]}` |
| GET | `/admin/accounts?search=&status=active\|suspended&deletion_requested=1&page=` | paginated subscribers |
| GET | `/admin/accounts/{id}` | plus `users`, `companies`, `vouchers_count` |
| POST | `/admin/accounts` | `{name, business_name, email, mobile?, password?}` → 201; no password = set-password email |
| POST | `/admin/accounts/{id}/suspend` · `/reactivate` | `{reason?}` |
| POST | `/admin/accounts/{id}/impersonate` | `{token, expires_at, user}`; 2 h token for the owner; 422 if suspended or deletion requested |
| POST | `/auth/impersonation/end` | revokes the impersonation token |

The app parks the admin token in secure storage while impersonating, and uses it (explicit Bearer) to list
subscribers for "Switch subscriber".

## Force update (agreed with web 16 Dec)

- Every request sends `X-App-Platform: android|ios` and `X-App-Version: <pubspec version name, no +build>`.
- `GET /app/version-check?platform=&version=` (no auth) → `{data: {update_required, latest_version, store_url, message}}`. Called at startup and on resume; network errors never block.
- Any API call from a version marked "update required" → **426** `{code: "UPDATE_REQUIRED", message, store_url, latest_version}` → app shows only the Update page.
- Admin: `GET/POST /admin/app-versions`, `PUT/DELETE /admin/app-versions/{id}` with `{platform, version, update_required, store_url?, message?}`.

## Batch 17 Dec (confirmed by web PR 19; source of truth: web 22-rest-api.md § Changes 17 Dec)

- `GET /companies/{c}/ledgers/{id}/balance?as_of=` → `{balance (signed, + = Dr), amount, balance_type}` (closing as of date); ledger/client/supplier list rows carry `balance`, `balance_type`.
- `DELETE` on each voucher type's path → 204; 422 `FY_LOCKED` / `VOUCHER_HAS_NOTES` / `BILL_HAS_ADJUSTMENTS` when refused.
- Payment QR (web T-265): bills print a QR made from the `upi_id` setting (`name@bank`, 422 otherwise). No QR image upload; `invoice_qr_url` is gone.
- PDF without `format` → invoice's own `template`, else company default. App sends `template` on create only when the user picked one ("Company default" = null).
- Lists return `meta.totals` over the whole filtered result: vouchers `{amount}`, ledgers `{debit, credit}`, products `{stock_value}`, admin accounts `{companies, users}`.
- Group admin: `/auth/me.admin_role` = `super|group`; `GET/POST /admin/admins`, `PUT /admin/admins/{id}` (super only); subscriber rows `admin: {id, name}`; super: `PUT /admin/accounts/{id}/admin {admin_id|null}`, `admin_id` on POST /admin/accounts; admins meta.totals `{count, accounts}`.

## Bill number and month lock, 24 Dec (web T-226, T-227; source of truth: web 22-rest-api.md § Changes 24 Dec)

- Voucher bodies take an optional `voucher_number`. The app sends it only when the field is filled. Errors: `DUPLICATE_NUMBER`, `errors.voucher_number`.
- Voucher objects have `month_locked`; changes in a locked month → 422 `MONTH_LOCKED`.
- `GET/POST /companies/{c}/month-locks`, `DELETE /companies/{c}/month-locks/{YYYY-MM}`; Unlock shows only when `meta.can_unlock`.
- Admin: `GET /admin/accounts/{id}/month-locks`, `DELETE /admin/accounts/{id}/month-locks/{lockId}`.

### Bank statements (25 Dec, web T-231)
- User object: `can_import_bank_statements` (main admin / group admin, also while viewing a subscriber). Everyone else gets 403 on these calls.
- `GET /companies/{c}/bank-statements` → earlier statements, `meta.accounts`; `POST` multipart `ledger_id`, `file` (PDF ≤ 10 MB) → statement; `needs_password` true = still locked.
- `POST …/{id}/password` {password} (422 `PDF_PASSWORD_WRONG`), `GET …/{id}`, `PUT …/{id}/lines/{line}` {counter_ledger_id, selected} → whole statement, `POST …/{id}/commit` → `meta.result` {imported, failed, suspense}, `DELETE …/{id}`.
- `PUT …/{id}/lines` {line_ids, counter_ledger_id} gives one ledger to many entries, saved ones included; `meta.result` {changed, skipped, failed}. With {line_ids, selected} it sets which entries Save takes.
- Bank Book rows carry `narration`, `reference` and `account` (all accounts together).

### Purchase bill from PDF (25 Dec, web T-247, web module 29)
- `POST /companies/{c}/purchases/from-pdf` multipart `file` (PDF ≤ 10 MB) → a draft; nothing is stored. The app changes the draft and sends all of it to `POST …/check` (sums, `problems`, `warnings` in `meta.check`) and `POST …/save` (the purchase; same `client_uuid` = same purchase).
- Lines with `charge` true go to the expense ledger named in `ledger` (null = the server picks); the check gives `ledger_id` (null = added on save) and `ledger_name` (web T-273).
- `POST`/`PUT /purchases` also take charges: items `{ledger_id, amount, gst_rate, description, hsn_sac}` without `product_id`; they come back with `is_purchase_charge` true. An edit must send them back.
- `product_id` / `supplier_id` null in the check = added on save. Error codes: `BILL_SCANNED`, `BILL_LOCKED`, `BILL_UNREADABLE`, `BILL_EMPTY`, `DUPLICATE_BILL`, `VALIDATION_FAILED`.

### Missing menu items, 25 Dec (web T-239..T-246; source of truth: web 22-rest-api.md and modules 26, 27, 28)
- New voucher resources: `delivery-challans`, `proforma-invoices`, `purchase-challans`, `stock-vouchers`, `gst-expenses`, `fixed-assets`; creates send `client_uuid`. A bill made from challans sends `source_voucher_ids`; vouchers carry `sources`, `billed_in`, `salesman`.
- Masters: `salesmen`, company `gst-rates` (`?active=1` for forms).
- Group `nature` is `asset`, `liability`, `income` or `expense`.
- Report keys: `sales-register-salesman`, `gstr-1`, `gstr-3b`, `gstr-2a`, `gstr-2b`, `eway-bill-register`, `e-invoice-register`.
- `eway-bills` and `e-invoices`: `GET` (register), `GET /pending`, `POST /file` (portal file), `POST /{id}/cancel`; e-way bill `POST`, `/{id}/number`, `GET /{id}/pdf`; e-invoice `POST`, `POST /import`. `portal-logins` `GET`, `PUT/DELETE /{service}` (never returns the password).
- `gst-statements` `POST` {file, kind, month} for GSTR-2A / 2B; `backup-export` `POST` {financial_year_id?}; `restores` `POST` file → `GET /{id}` → `POST /{id}/start` {name}.
