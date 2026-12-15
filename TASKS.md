# TASKS — Flutter App (Aristo: Billing & GST)

**Launch target:** 22 Dec 2026 (store submission). Today: 15 Dec 2026.
**Status legend:** ⬜ To do · 🟨 In progress · 🟦 Blocked · ✅ Done · ⏸ Deferred
**Priority:** **P0** = needed for 22 Dec launch · **P1** = right after launch · **P2** = later

> ⚠️ Development has **not** started. Akash must explicitly say "start" before any task moves
> to In progress. The P0/P1 split below is a **proposal for Akash to confirm** — 7 days is very
> tight for the full client spec, so P0 is the smallest set that makes a usable, store-ready app.
>
> Store review time (Apple 1–3 days, Google new-account review can take up to 7 days) means
> builds must be submitted around **19–20 Dec** to have a chance of going live by 22 Dec.

## Progress summary

| Area | Total | Done | Progress |
|---|---|---|---|
| Docs (DOC) | 3 | 2 | 67 % |
| Infra (INF) | 8 | 0 | 0 % |
| P0 feature tasks (CORE…REL) | 79 | 0 | 0 % |
| P1 / P2 feature tasks | 15 | 0 | 0 % |

Update this table whenever task statuses change.

## Dependencies on the web/API repo (blocking)

| ID | Needs from `billing_gst_web_api` | Blocks | Status |
|---|---|---|---|
| DEP-01 | Auth endpoints live on staging (+ staging URL, test account) | AUTH, everything | ⬜ |
| DEP-02 | Company, lookups, FY endpoints | COM | ⬜ |
| DEP-03 | Masters endpoints (groups, ledgers, clients, suppliers, products) | masters | ⬜ |
| DEP-04 | Sales/purchase + calculate + PDF endpoints | SAL, PUR, PDF | ⬜ |
| DEP-05 | Receipt/payment/journal/notes endpoints | RCP, PAY, JRN, CDN | ⬜ |
| DEP-06 | Reports endpoint with column metadata | RPT, ACR, DSH | ⬜ |
| DEP-07 | Account deletion endpoint (`POST /auth/delete-account`, documented in web PR #1) | AUTH-07 | 🟨 documented, not built |
| DEP-08 | Shared GST test vectors file | TST-01 | ⬜ |

## Owner inputs needed (Akash)

| ID | Item | Status |
|---|---|---|
| OWN-01 | Confirm P0/P1 split in this file | ⬜ |
| OWN-02 | App/bundle ID: `billing.aristo.org` (confirmed 15 Dec) | ✅ |
| OWN-03 | App icon, splash, brand colours | ⬜ |
| OWN-04 | Privacy policy + terms URLs, support email | ⬜ |
| OWN-05 | Play Console + App Store Connect access / who uploads; Apple developer team ID | ⬜ |
| OWN-06 | Store listing text + screenshots approval | ⬜ |
| OWN-07 | Cancel semantics (Tally way) and negative stock (company setting, default off) | ✅ confirmed 15 Dec |

## DOC — Documentation

| ID | Task | Pri | Status | Progress | Notes |
|---|---|---|---|---|---|
| APP-DOC-01 | Write rules, standards, architecture, security, testing, module docs, tasks, AI index, CLAUDE.md | P0 | ✅ | 100 % | This PR |
| APP-DOC-02 | Align `docs/API_CONTRACT.md` with web repo `docs/modules/22-rest-api.md` | P0 | ✅ | 100 % | Aligned 15 Dec with web PR #1; re-check if that PR changes |
| APP-DOC-03 | Store listing texts, Data Safety form, Apple privacy labels | P0 | ⬜ | 0 % | Needs OWN-04 |

## INF — Project setup & infrastructure

| ID | Task | Pri | Status | Progress | Notes |
|---|---|---|---|---|---|
| APP-INF-01 | Create Flutter project, folders per STANDARDS §3, lints, `.gitignore` for secrets | P0 | ⬜ | 0 % | |
| APP-INF-02 | Flavors (dev/staging/prod) via `--dart-define`, app names, bundle IDs | P0 | ⬜ | 0 % | ID `billing.aristo.org` |
| APP-INF-03 | Core: ApiClient, interceptors, ErrorMapper, Result/AppFailure, Logger | P0 | ⬜ | 0 % | |
| APP-INF-04 | GitHub Actions CI: format, analyze, tests | P0 | ⬜ | 0 % | |
| APP-INF-05 | Theme (M3 light/dark), app shell, router + guards, l10n setup | P0 | ⬜ | 0 % | |
| APP-INF-06 | Shared widgets: MoneyField, QtyField, searchable picker, date/range picker, paginated list, empty/error states | P0 | ⬜ | 0 % | |
| APP-INF-07 | Android signing (Play App Signing), iOS signing & capabilities | P0 | ⬜ | 0 % | Needs OWN-05 |
| APP-INF-08 | App icon & splash | P0 | ⬜ | 0 % | Needs OWN-03 |

## CORE — Shared logic

| ID | Task | Pri | Status | Progress | Notes |
|---|---|---|---|---|---|
| APP-CORE-01 | Money/Decimal helpers + INR (lakh/crore) formatting | P0 | ⬜ | 0 % | |
| APP-CORE-02 | Validators: GSTIN checksum, PAN, mobile, pincode, IFSC, HSN, email | P0 | ⬜ | 0 % | |
| APP-CORE-03 | GstPreviewCalculator per rules doc | P0 | ⬜ | 0 % | Needs DEP-08 for vectors |
| APP-CORE-04 | FileService: download, open, print, share, temp cleanup | P0 | ⬜ | 0 % | |
| APP-CORE-05 | MasterDataCache for states, units, GST rates, templates | P0 | ⬜ | 0 % | |

## AUTH — Auth & account (`docs/modules/01_auth_account.md`)

| ID | Task | Pri | Status | Progress | Notes |
|---|---|---|---|---|---|
| APP-AUTH-01 | Secure token storage + SessionController + splash bootstrap | P0 | ⬜ | 0 % | |
| APP-AUTH-02 | Login screen | P0 | ⬜ | 0 % | |
| APP-AUTH-03 | Register screen | P0 | ⬜ | 0 % | |
| APP-AUTH-04 | Forgot password | P0 | ⬜ | 0 % | |
| APP-AUTH-05 | Logout (revoke + wipe) and 401 handling | P0 | ⬜ | 0 % | |
| APP-AUTH-06 | Profile + change password | P0 | ⬜ | 0 % | |
| APP-AUTH-07 | Delete account (Apple requirement) | P0 | ⬜ | 0 % | Needs DEP-07 |
| APP-AUTH-08 | Plan screen (limits from API) | P1 | ⬜ | 0 % | |
| APP-AUTH-09 | App lock with biometrics | P2 | ⬜ | 0 % | |

## COM — Company & context (`02_company.md`)

| ID | Task | Pri | Status | Progress | Notes |
|---|---|---|---|---|---|
| APP-COM-01 | AppContextController (active company + FY, persistence, invalidation) | P0 | ⬜ | 0 % | |
| APP-COM-02 | Company list + view | P0 | ⬜ | 0 % | |
| APP-COM-03 | Company form with state → state code, GSTIN/PAN checks | P0 | ⬜ | 0 % | |
| APP-COM-04 | Logo upload | P0 | ⬜ | 0 % | |
| APP-COM-05 | Select-company screen + first-company wizard | P0 | ⬜ | 0 % | |
| APP-COM-06 | Company/FY switcher in app bar | P0 | ⬜ | 0 % | |

## DSH — Dashboard (`03_dashboard.md`)

| ID | Task | Pri | Status | Progress | Notes |
|---|---|---|---|---|---|
| APP-DSH-01 | KPI cards + quick actions | P0 | ⬜ | 0 % | |
| APP-DSH-02 | Monthly sales & GST charts | P0 | ⬜ | 0 % | |
| APP-DSH-03 | Low stock list | P0 | ⬜ | 0 % | |

## Masters

| ID | Task | Pri | Status | Progress | Notes |
|---|---|---|---|---|---|
| APP-GRP-01 | Group tree list | P0 | ⬜ | 0 % | `04_accounting_groups.md` |
| APP-GRP-02 | Group create/edit/delete (system guard) | P0 | ⬜ | 0 % | |
| APP-GRP-03 | Group detail with ledgers + group-wise report link | P1 | ⬜ | 0 % | |
| APP-LED-01 | Ledger list | P0 | ⬜ | 0 % | `05_ledgers.md` |
| APP-LED-02 | Ledger form (group-dependent fields) | P0 | ⬜ | 0 % | |
| APP-LED-03 | Ledger transaction history | P0 | ⬜ | 0 % | |
| APP-LED-04 | Delete guard (`can_delete`) | P0 | ⬜ | 0 % | |
| APP-CLI-01 | Client list with outstanding | P0 | ⬜ | 0 % | `06_clients.md` |
| APP-CLI-02 | Client form + GSTIN validation | P0 | ⬜ | 0 % | |
| APP-CLI-03 | Client detail: sales history, outstanding | P0 | ⬜ | 0 % | |
| APP-CLI-04 | Quick-add client from invoice | P0 | ⬜ | 0 % | |
| APP-SUP-01 | Supplier list | P0 | ⬜ | 0 % | `07_suppliers.md` |
| APP-SUP-02 | Supplier form | P0 | ⬜ | 0 % | |
| APP-SUP-03 | Supplier detail: purchase history, outstanding | P0 | ⬜ | 0 % | |
| APP-SUP-04 | Quick-add supplier from purchase | P1 | ⬜ | 0 % | |
| APP-PRD-01 | Product list + category filter + stock | P0 | ⬜ | 0 % | `08_products_stock.md` |
| APP-PRD-02 | Product form with GST preview | P0 | ⬜ | 0 % | |
| APP-PRD-03 | Categories CRUD | P0 | ⬜ | 0 % | |
| APP-PRD-04 | Product detail + stock movements | P1 | ⬜ | 0 % | |
| APP-PRD-05 | Quick-add product from invoice | P1 | ⬜ | 0 % | |

## Vouchers

| ID | Task | Pri | Status | Progress | Notes |
|---|---|---|---|---|---|
| APP-SAL-01 | Sales invoice list + filters | P0 | ⬜ | 0 % | `09_sales_invoice.md` |
| APP-SAL-02 | Sales invoice form (header, line editor, live GST preview) | P0 | ⬜ | 0 % | Biggest task |
| APP-SAL-03 | Save/edit with `client_uuid`, server values replace preview | P0 | ⬜ | 0 % | |
| APP-SAL-04 | Invoice detail (postings, audit) | P0 | ⬜ | 0 % | |
| APP-SAL-05 | PDF view / print / share | P0 | ⬜ | 0 % | Uses CORE-04 |
| APP-SAL-06 | Cancel | P0 | ⬜ | 0 % | |
| APP-SAL-07 | Duplicate | P0 | ⬜ | 0 % | |
| APP-SAL-08 | Invoice design (Classic/Modern/Compact) + copy type selection per print | P0 | ⬜ | 0 % | |
| APP-SAL-09 | Block (or warn if company allows negative stock) when qty > available | P0 | ⬜ | 0 % | Setting default off = block |
| APP-PUR-01 | Purchase list | P0 | ⬜ | 0 % | `10_purchase.md` |
| APP-PUR-02 | Purchase form + preview | P0 | ⬜ | 0 % | Reuses SAL line editor |
| APP-PUR-03 | Save/edit/detail | P0 | ⬜ | 0 % | |
| APP-PUR-04 | Cancel | P0 | ⬜ | 0 % | |
| APP-PUR-05 | Duplicate supplier bill warning | P1 | ⬜ | 0 % | |
| APP-RCP-01 | Receipt list + form | P0 | ⬜ | 0 % | `11_receipt_payment.md` |
| APP-RCP-02 | Bill-wise adjustment + advance | P0 | ⬜ | 0 % | |
| APP-RCP-03 | Multiple-entry receipt | P1 | ⬜ | 0 % | |
| APP-RCP-04 | Receipt PDF/share, cancel | P0 | ⬜ | 0 % | |
| APP-PAY-01 | Payment list + form | P0 | ⬜ | 0 % | |
| APP-PAY-02 | Bill-wise adjustment + advance | P0 | ⬜ | 0 % | |
| APP-PAY-03 | Multiple-entry payment | P1 | ⬜ | 0 % | |
| APP-PAY-04 | Payment PDF/share, cancel | P0 | ⬜ | 0 % | |
| APP-JRN-01 | Journal form with balance check | P0 | ⬜ | 0 % | `12_journal.md` |
| APP-JRN-02 | Journal list/detail/cancel | P0 | ⬜ | 0 % | |
| APP-JRN-03 | Entry templates (depreciation, prepaid…) | P2 | ⬜ | 0 % | |
| APP-CDN-01 | Credit note (GST, against invoice) | P0 | ⬜ | 0 % | `13_credit_debit_notes.md` |
| APP-CDN-02 | Debit note (GST, against purchase) | P0 | ⬜ | 0 % | |
| APP-CDN-03 | Financial (non-GST) credit/debit notes | P1 | ⬜ | 0 % | |
| APP-CDN-04 | Notes PDF/share, cancel | P0 | ⬜ | 0 % | |

## Reports

| ID | Task | Pri | Status | Progress | Notes |
|---|---|---|---|---|---|
| APP-RPT-01 | Generic ReportScreen (filters, table/cards, totals, drill-down, export) | P0 | ⬜ | 0 % | `14_billing_reports.md` |
| APP-RPT-02 | Reports menu (billing + accounting) | P0 | ⬜ | 0 % | |
| APP-RPT-03 | ★ billing reports wired (sales register variants, monthly summary, GST rate-wise, current stock, purchase register, customer/supplier outstanding) | P0 | ⬜ | 0 % | |
| APP-RPT-04 | Quantity reports, stock register, P&L summary | P1 | ⬜ | 0 % | |
| APP-ACR-01 | ★ accounting reports wired (day book, cash, bank, ledger book, TB, P&L, BS, receivable/payable, GST input/output) | P0 | ⬜ | 0 % | `15_accounting_reports.md` |
| APP-ACR-02 | TB / P&L / BS special two-column layouts | P0 | ⬜ | 0 % | |
| APP-ACR-03 | Registers (voucher, journal, payment, receipt, CN, DN), group summary, bill-wise, cash flow | P1 | ⬜ | 0 % | |

## Settings, export, import

| ID | Task | Pri | Status | Progress | Notes |
|---|---|---|---|---|---|
| APP-SET-01 | Settings menu + FY management | P0 | ⬜ | 0 % | `16_settings.md` |
| APP-SET-02 | Numbering series | P0 | ⬜ | 0 % | |
| APP-SET-03 | Invoice format & customization | P0 | ⬜ | 0 % | |
| APP-SET-04 | GST config, round-off, allow negative stock (default off) | P0 | ⬜ | 0 % | |
| APP-SET-05 | About, legal links, theme | P0 | ⬜ | 0 % | Needs OWN-04 |
| APP-SET-06 | Backup info screen | P1 | ⬜ | 0 % | |
| APP-IMP-01 | Excel import (clients, suppliers, products, ledgers) | P0 | ⬜ | 0 % | `18_import.md`; Akash: needed before launch for verifying |
| APP-IMP-02 | Tally XML import | P2 | ⬜ | 0 % | |

## TST & RELEASE

| ID | Task | Pri | Status | Progress | Notes |
|---|---|---|---|---|---|
| APP-TST-01 | Unit tests: calculator (shared vectors), validators, money | P0 | ⬜ | 0 % | `TESTING.md` |
| APP-TST-02 | Contract tests for each repository | P0 | ⬜ | 0 % | |
| APP-TST-03 | Widget tests for key forms | P0 | ⬜ | 0 % | |
| APP-TST-04 | E2E critical journeys on staging | P0 | ⬜ | 0 % | |
| APP-REL-01 | Android release build + internal testing track | P0 | ⬜ | 0 % | Target 19 Dec |
| APP-REL-02 | iOS build + TestFlight | P0 | ⬜ | 0 % | Target 19 Dec |
| APP-REL-03 | Store submission (both) | P0 | ⬜ | 0 % | Target 20 Dec |

## Post-launch / later (P2) — see `docs/modules/19_future_roadmap.md`
Offline SQLite sync · thermal/Bluetooth printer · barcode · e-Invoice / e-Way Bill · GSTR-1 ·
multi-user roles · paid plans · contra voucher · stock journal.

## Notes log
- 2026-12-15: Akash confirmed: Tally-way cancel/edit, negative stock as company setting (default off), no free-plan limits now, Excel import before launch.
- 2026-12-15: Docs created. API conventions agreed with the web/API docs thread (see
  `docs/API_CONTRACT.md`). No code written.
