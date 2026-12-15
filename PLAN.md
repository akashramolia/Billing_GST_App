# PLAN — Task-wise development plan (Flutter app)

Approved to start by Akash on 15 Dec 2026. Work is organised and tracked **by task and order,
not by dates**. Task IDs refer to `TASKS.md`; status/progress is tracked there. Each phase ends
with a PR into `main`.

## Strategy

The backend is built in parallel, so the app is built **against the agreed API contract**
(`docs/API_CONTRACT.md` → web repo `docs/modules/22-rest-api.md`) and switched to the live API as
each endpoint lands. A few **generic building blocks** keep each module small:

1. `PagedListView` — search, pagination, pull-to-refresh, empty/error states.
2. `CrudRepository` — list/get/create/update/delete for any company-scoped resource.
3. `ItemVoucherForm` — one line-item editor for sales, purchase, credit and debit notes.
4. `LedgerLinesForm` — receipt, payment and journal lines.
5. `ReportScreen` — any report key, filters, table/cards, totals, PDF/XLSX export.
6. `FileService` — download, preview, print, share any server PDF/XLSX.

## Phases (in order)

| # | Phase | Tasks | Output |
|---|---|---|---|
| 1 | Foundation | INF-01, INF-03, INF-04, INF-05, INF-06, CORE-01…05 | Flutter project, core network/money/validators/GST calculator, app shell + router, CI, unit tests |
| 2 | Auth & company | AUTH-01…07, COM-01…06 | Login/register/forgot/profile/delete account, company CRUD + logo, company/FY switcher |
| 3 | Masters | GRP, LED, CLI, SUP, PRD (P0) | All master lists, forms, details, quick-add |
| 4 | Vouchers | SAL, PUR, RCP, PAY, JRN, CDN (P0) | Item & ledger voucher forms, detail, cancel, duplicate, PDF/print/share |
| 5 | Reports & dashboard | RPT, ACR, DSH (P0) | Generic report screen wired to all ★ reports; dashboard KPIs + charts |
| 6 | Settings & import | SET (P0), IMP-01 | FY, numbering, invoice design, GST config, negative stock, Excel import |
| 7 | Integration & QA | TST-01…04 | Run against the live API, fix contract gaps, E2E journeys, device QA |
| 8 | Release | INF-02, INF-07, INF-08, REL-01…03, DOC-03 | Signed builds, Play internal track + TestFlight, store submission |
| 9 | Post-launch | P1, then P2 tasks | In TASKS.md order |

## Dependencies & risks

| Risk | Mitigation |
|---|---|
| Backend endpoints not ready | Build against the contract; integration phase fixes gaps; keep `docs/API_CONTRACT.md` in sync with the web thread |
| Store review time | Use internal testing track / TestFlight while review runs |
| iOS build needs a Mac + Apple account | Build on Akash's Mac or a GitHub Actions macOS runner — needs Apple certificates from Akash |
| Owner inputs (icon, colours, privacy URL, store access) | Placeholders until provided; tracked as OWN-03…06 |
