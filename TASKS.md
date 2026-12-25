# TASKS — Flutter App (Aristo: Billing & GST)

Work is tracked **by task and order, not by dates** (Akash, 15 Dec). Order of phases: `PLAN.md`.
**Status legend:** ⬜ To do · 🟨 In progress · 🟦 Blocked · ✅ Done · ⏸ Deferred
**Priority:** **P0** = needed for first launch · **P1** = right after launch · **P2** = later

> Development approved by Akash on 15 Dec 2026.

## Progress summary

| Area | Total | Done | Progress |
|---|---|---|---|
| Docs (DOC) | 3 | 2 | 67 % |
| Infra (INF) | 8 | 4 | 50 % (INF-05 90 %; INF-02/07/08 release phase) |
| P0 feature tasks (CORE…REL) | 79 | 6 | ~75 % (code done for all screens; API integration, E2E, release left) |
| P1 / P2 feature tasks | 27 | 0 | menu items of 25 Dec at 90 % |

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
| DEP-08 | Shared GST test vectors file | TST-01 | 🟨 app copy in `test/fixtures/gst_vectors.json`, sent to web thread |

## Owner inputs needed (Akash)

| ID | Item | Status |
|---|---|---|
| OWN-01 | Confirm P0/P1 split in this file | ⬜ |
| OWN-02 | App/bundle ID: `billing.aristo.org` (confirmed 15 Dec) | ✅ |
| OWN-03 | App icon, splash, brand colours | ⬜ |
| OWN-04 | Privacy policy + terms URLs, support email | ✅ live on web: /billing/privacy, /billing/terms, /billing/delete-account; info.aristo.org@gmail.com |
| OWN-05 | Play Console + App Store Connect access / who uploads; Apple developer team ID | 🟨 Akash asked for Play upload by pipeline (17 Dec); upload key, GitHub secrets and Play service account are his to add |
| OWN-06 | Store listing text + screenshots approval | ⬜ |
| OWN-07 | Cancel semantics (Tally way) and negative stock (company setting, default off) | ✅ confirmed 15 Dec |

## DOC — Documentation

| ID | Task | Pri | Status | Progress | Notes |
|---|---|---|---|---|---|
| APP-DOC-01 | Write rules, standards, architecture, security, testing, module docs, tasks, AI index, CLAUDE.md | P0 | ✅ | 100 % | PR #1 |
| APP-DOC-02 | Align `docs/API_CONTRACT.md` with web repo `docs/modules/22-rest-api.md` | P0 | ✅ | 100 % | Aligned 15 Dec with web PR #1; re-check if that PR changes |
| APP-DOC-03 | Store listing texts, Data Safety form, Apple privacy labels | P0 | 🟨 | 60 % | Play listing text, icon, feature graphic, screenshots drafted 17 Dec (kept outside the repo); Apple labels left |

## INF — Project setup & infrastructure

| ID | Task | Pri | Status | Progress | Notes |
|---|---|---|---|---|---|
| APP-INF-01 | Create Flutter project, folders per STANDARDS §3, lints, `.gitignore` for secrets | P0 | ✅ | 100 % | |
| APP-INF-02 | Flavors (dev/staging/prod) via `--dart-define`, app names, bundle IDs | P0 | ⬜ | 0 % | ID `billing.aristo.org` |
| APP-INF-03 | Core: ApiClient, interceptors, ErrorMapper, Result/AppFailure, Logger | P0 | ✅ | 100 % | |
| APP-INF-04 | GitHub Actions CI: format, analyze, tests | P0 | ✅ | 100 % | |
| APP-INF-05 | Theme (M3 light/dark), app shell, router + guards, l10n setup | P0 | 🟨 | 90 % | l10n (ARB files) deferred; en_IN formatting in place. 22 Dec (Akash: "dark theme means black, not blue"): Dark uses black `#0A0A0A` and neutral greys for every background (cards, app bar, dialogs, sheets, menus, inputs, summary card, totals bars); brand blue/orange stay on buttons. `AristoColors.figure` / `totalBar` for amounts and totals rows; test `theme_test.dart` |
| APP-INF-06 | Shared widgets: MoneyField, QtyField, searchable picker, date/range picker, paginated list, empty/error states | P0 | ✅ | 100 % | |
| APP-INF-07 | Android signing (Play App Signing), iOS signing & capabilities | P0 | 🟨 | 60 % | Android: Gradle reads `android/key.properties`; CI signs from repository secrets; upload key made 17 Dec and secrets added 24 Dec. iOS left |
| APP-INF-08 | App icon & splash | P0 | 🟨 | 70 % | Icon + login logo from the Aristo app logo (16 Dec); native splash left |

## CORE — Shared logic

| ID | Task | Pri | Status | Progress | Notes |
|---|---|---|---|---|---|
| APP-CORE-01 | Money/Decimal helpers + INR (lakh/crore) formatting | P0 | ✅ | 100 % | |
| APP-CORE-02 | Validators: GSTIN checksum, PAN, mobile, pincode, IFSC, HSN, email | P0 | ✅ | 100 % | |
| APP-CORE-03 | GstPreviewCalculator per rules doc | P0 | ✅ | 100 % | Needs DEP-08 for vectors |
| APP-CORE-04 | FileService: download, open, print, share, temp cleanup | P0 | ✅ | 100 % | |
| APP-CORE-05 | MasterDataCache for states, units, GST rates, templates | P0 | ✅ | 100 % | |

## AUTH — Auth & account (`docs/modules/01_auth_account.md`)

| ID | Task | Pri | Status | Progress | Notes |
|---|---|---|---|---|---|
| APP-AUTH-01 | Secure token storage + SessionController + splash bootstrap | P0 | 🟨 | 90 % | Code done; verify on staging (phase 7) |
| APP-AUTH-02 | Login screen | P0 | 🟨 | 90 % | Code done; verify on staging (phase 7) |
| APP-AUTH-03 | Register screen | P0 | 🟨 | 90 % | Code done; verify on staging (phase 7) |
| APP-AUTH-04 | Forgot password | P0 | 🟨 | 90 % | Code done; verify on staging (phase 7) |
| APP-AUTH-05 | Logout (revoke + wipe) and 401 handling | P0 | 🟨 | 90 % | Code done; verify on staging (phase 7) |
| APP-AUTH-06 | Profile + change password | P0 | 🟨 | 90 % | Code done; verify on staging (phase 7) |
| APP-AUTH-07 | Delete account (Apple requirement) | P0 | 🟨 | 90 % | Code done; verify on staging (phase 7); Needs DEP-07 |
| APP-AUTH-08 | Dropped (Akash, 25 Dec): the app never mentions plans | – | – | – | APP-PLN-01 |
| APP-AUTH-09 | App lock with biometrics | P2 | ⬜ | 0 % | |
| APP-AUTH-10 | Password self-service (Akash 18 Dec): "Change password" right in Settings → Account and in the admin Account tab; show/hide toggle; new must differ from current; "Forgot current password?" emails a reset link to the signed-in email. Mobile is required at sign-up and must be unique (server message shown under the field) | P0 | 🟨 | 90 % | Needs web PR (mobile unique, password-changed email); verify on device |

## COM — Company & context (`02_company.md`)

| ID | Task | Pri | Status | Progress | Notes |
|---|---|---|---|---|---|
| APP-COM-01 | AppContextController (active company + FY, persistence, invalidation) | P0 | 🟨 | 90 % | Code done; verify on staging (phase 7) |
| APP-COM-02 | Company list + view | P0 | 🟨 | 90 % | Code done; verify on staging (phase 7) |
| APP-COM-03 | Company form with state → state code, GSTIN/PAN checks | P0 | 🟨 | 90 % | Code done; verify on staging (phase 7) |
| APP-COM-04 | Logo upload | P0 | 🟨 | 90 % | Code done; verify on staging (phase 7) |
| APP-COM-05 | Select-company screen + first-company wizard | P0 | 🟨 | 90 % | Code done; verify on staging (phase 7) |
| APP-COM-06 | Company/FY switcher in app bar | P0 | 🟨 | 90 % | Code done; verify on staging (phase 7) |

## DSH — Dashboard (`03_dashboard.md`)

| ID | Task | Pri | Status | Progress | Notes |
|---|---|---|---|---|---|
| APP-DSH-01 | KPI cards + quick actions | P0 | 🟨 | 90 % | Code done; verify on staging (phase 7) |
| APP-DSH-02 | Monthly sales & GST charts | P0 | 🟨 | 90 % | Code done; verify on staging (phase 7) |
| APP-DSH-03 | Low stock list | P0 | 🟨 | 90 % | Code done; verify on staging (phase 7) |

## Masters

| ID | Task | Pri | Status | Progress | Notes |
|---|---|---|---|---|---|
| APP-GRP-01 | Group tree list | P0 | 🟨 | 90 % | Code done; verify on staging (phase 7); `04_accounting_groups.md` |
| APP-GRP-02 | Group create/edit/delete (system guard) | P0 | 🟨 | 90 % | Code done; verify on staging (phase 7) |
| APP-GRP-03 | Group detail with ledgers + group-wise report link | P1 | ⬜ | 0 % | |
| APP-LED-01 | Ledger list | P0 | 🟨 | 90 % | Code done; verify on staging (phase 7); `05_ledgers.md` |
| APP-LED-02 | Ledger form (group-dependent fields) | P0 | 🟨 | 90 % | Code done; verify on staging (phase 7) |
| APP-LED-03 | Ledger transaction history | P0 | 🟨 | 90 % | Code done; verify on staging (phase 7) |
| APP-LED-04 | Delete guard (`can_delete`) | P0 | 🟨 | 90 % | Code done; verify on staging (phase 7) |
| APP-CLI-01 | Client list with outstanding | P0 | 🟨 | 90 % | Code done; verify on staging (phase 7); `06_clients.md` |
| APP-CLI-02 | Client form + GSTIN validation | P0 | 🟨 | 90 % | Code done; verify on staging (phase 7) |
| APP-CLI-03 | Client detail: sales history, outstanding | P0 | 🟨 | 90 % | Code done; verify on staging (phase 7) |
| APP-CLI-04 | Quick-add client from invoice | P0 | 🟨 | 90 % | Code done; verify on staging (phase 7) |
| APP-CLI-05 | Fetch business details from a GST number (Akash 24 Dec): **Fetch** button in the GSTIN field of client, supplier, ledger and company forms fills name (if empty), address, city, pincode, state, PAN; warns when the GSTIN is not active | P1 | 🟨 | 90 % | Needs web T-222; hidden until Akash adds the lookup key in web admin → GST lookup, then check a real GSTIN; `gstin_lookup.dart`, tests `gstin_lookup_test.dart` |
| APP-SUP-01 | Supplier list | P0 | 🟨 | 90 % | Code done; verify on staging (phase 7); `07_suppliers.md` |
| APP-SUP-02 | Supplier form | P0 | 🟨 | 90 % | Code done; verify on staging (phase 7) |
| APP-SUP-03 | Supplier detail: purchase history, outstanding | P0 | 🟨 | 90 % | Code done; verify on staging (phase 7) |
| APP-SUP-04 | Quick-add supplier from purchase | P1 | ⬜ | 0 % | |
| APP-PRD-01 | Product list + category filter + stock | P0 | 🟨 | 90 % | Code done; verify on staging (phase 7); `08_products_stock.md` |
| APP-PRD-02 | Product form with GST preview | P0 | 🟨 | 90 % | Code done; verify on staging (phase 7) |
| APP-PRD-03 | Categories CRUD | P0 | 🟨 | 90 % | Code done; verify on staging (phase 7) |
| APP-PRD-04 | Product detail + stock movements | P1 | 🟨 | 90 % | Code done; verify on staging (phase 7) |
| APP-PRD-05 | Quick-add product from invoice | P1 | ⬜ | 0 % | |

## Vouchers

| ID | Task | Pri | Status | Progress | Notes |
|---|---|---|---|---|---|
| APP-SAL-01 | Sales invoice list + filters | P0 | 🟨 | 90 % | Code done; verify on staging (phase 7); `09_sales_invoice.md` |
| APP-SAL-02 | Sales invoice form (header, line editor, live GST preview) | P0 | 🟨 | 90 % | Code done; verify on staging (phase 7); Biggest task |
| APP-SAL-03 | Save/edit with `client_uuid`, server values replace preview | P0 | 🟨 | 90 % | Code done; verify on staging (phase 7) |
| APP-SAL-04 | Invoice detail (postings, audit) | P0 | 🟨 | 90 % | Code done; verify on staging (phase 7) |
| APP-SAL-05 | PDF view / print / share | P0 | 🟨 | 90 % | Code done; verify on staging (phase 7); Uses CORE-04 |
| APP-SAL-06 | Cancel | P0 | 🟨 | 90 % | Code done; verify on staging (phase 7) |
| APP-SAL-07 | Duplicate | P0 | 🟨 | 90 % | Code done; verify on staging (phase 7) |
| APP-SAL-08 | Invoice design (Classic/Modern/Compact) + copy type selection per print | P0 | 🟨 | 90 % | Code done; verify on staging (phase 7) |
| APP-SAL-09 | Block (or warn if company allows negative stock) when qty > available | P0 | 🟨 | 90 % | Code done; verify on staging (phase 7); Setting default off = block |
| APP-SAL-10 | Export sales to Tally (XML): period + voucher type, download, save or share | P1 | 🟨 | 90 % | Asked by Akash 16 Dec ("same in app" as web); API live (web PR #16). Code + tests done; verify on a phone. `09_sales_invoice.md` |
| APP-SAL-12 | Client required on every sales bill (Akash 22 Dec): sales form Client field is required with "Choose a client for this sales bill."; the "leave empty for a cash sale" hint and the Cash customer name / Mobile fields are gone. Old bills without a client still open; an edit asks for one | P0 | 🟨 | 90 % | Web/API side web T-215 (API returns 422 on sales create/edit without `party_ledger_id`). `PickerField.requiredMessage`; test `test/widget/sales_client_required_test.dart` |
| APP-SAL-13 | Bill / voucher number can be typed on a new voucher and changed on an edit (Akash 24 Dec); the server refuses a used one | P0 | 🟨 | 90 % | Web T-226; `voucher_number_field.dart`, `09_sales_invoice.md` |
| APP-PUR-01 | Purchase list | P0 | 🟨 | 90 % | Code done; verify on staging (phase 7); `10_purchase.md` |
| APP-PUR-02 | Purchase form + preview | P0 | 🟨 | 90 % | Code done; verify on staging (phase 7); Reuses SAL line editor |
| APP-PUR-03 | Save/edit/detail | P0 | 🟨 | 90 % | Code done; verify on staging (phase 7) |
| APP-PUR-04 | Cancel | P0 | 🟨 | 90 % | Code done; verify on staging (phase 7) |
| APP-PUR-05 | Duplicate supplier bill warning | P1 | ⬜ | 0 % | |
| APP-RCP-01 | Receipt list + form | P0 | 🟨 | 90 % | Code done; verify on staging (phase 7); `11_receipt_payment.md` |
| APP-RCP-02 | Bill-wise adjustment + advance | P0 | 🟨 | 90 % | Code done; verify on staging (phase 7) |
| APP-RCP-03 | Multiple-entry receipt | P1 | ⬜ | 0 % | |
| APP-RCP-04 | Receipt PDF/share, cancel | P0 | 🟨 | 90 % | Code done; verify on staging (phase 7) |
| APP-PAY-01 | Payment list + form | P0 | 🟨 | 90 % | Code done; verify on staging (phase 7) |
| APP-PAY-02 | Bill-wise adjustment + advance | P0 | 🟨 | 90 % | Code done; verify on staging (phase 7) |
| APP-PAY-03 | Multiple-entry payment | P1 | ⬜ | 0 % | |
| APP-PAY-04 | Payment PDF/share, cancel | P0 | 🟨 | 90 % | Code done; verify on staging (phase 7) |
| APP-JRN-01 | Journal form with balance check | P0 | 🟨 | 90 % | Code done; verify on staging (phase 7); `12_journal.md` |
| APP-JRN-02 | Journal list/detail/cancel | P0 | 🟨 | 90 % | Code done; verify on staging (phase 7) |
| APP-JRN-03 | Entry templates (depreciation, prepaid…) | P2 | ⬜ | 0 % | |
| APP-CDN-01 | Credit note (GST, against invoice) | P0 | 🟨 | 90 % | Code done; verify on staging (phase 7); `13_credit_debit_notes.md` |
| APP-CDN-02 | Debit note (GST, against purchase) | P0 | 🟨 | 90 % | Code done; verify on staging (phase 7) |
| APP-CDN-03 | Financial (non-GST) credit/debit notes | P1 | 🟨 | 90 % | Code done; verify on staging (phase 7) |
| APP-CDN-04 | Notes PDF/share, cancel | P0 | 🟨 | 90 % | Code done; verify on staging (phase 7) |

## Reports

| ID | Task | Pri | Status | Progress | Notes |
|---|---|---|---|---|---|
| APP-RPT-01 | Generic ReportScreen (filters, table/cards, totals, drill-down, export) | P0 | 🟨 | 90 % | Code done; verify on staging (phase 7); `14_billing_reports.md` |
| APP-RPT-02 | Reports menu (billing + accounting) | P0 | 🟨 | 90 % | Code done; verify on staging (phase 7) |
| APP-RPT-03 | ★ billing reports wired (sales register variants, monthly summary, GST rate-wise, current stock, purchase register, customer/supplier outstanding) | P0 | 🟨 | 90 % | Code done; verify on staging (phase 7) |
| APP-RPT-04 | Quantity reports, stock register, P&L summary | P1 | 🟨 | 90 % | Code done; verify on staging (phase 7) |
| APP-RPT-05 | Reports redesign (Akash 17 Dec, sample approved): menu with search, pinned reports and section tiles; report screen with period sheet (presets + from/to), summary card from `meta.summary`, row cards (title, main amount, details, figures, share bar), Dr/Cr books, grouped rows for TB/P&L/BS, search, sort, tablet table with navy totals row, totals bar with PDF / Excel, export sheet (PDF, Excel, share PDF) | P0 | 🟨 | 90 % | Web PR 20 adds `meta.summary`; logic in `report_view.dart` with unit tests; verify on device |
| APP-RPT-06 | Fix (Akash 18 Dec): Sales register "Date-wise" sent `group_by=date` and the server said "The selected group by is invalid"; now sends `none` (web PR 21 also accepts `date` for older APKs). Receipt view shows ledger names, bill numbers and postings once web PR 21 is live | P0 | 🟨 | 90 % | Unit test checks every `group_by` value; verify on device |
| APP-RPT-10 | P&L and Balance Sheet in Tally format and Miracle format (Akash 18 Dec, sample PDFs; web T-142): Tally / Miracle chips, Options sheet (Detailed/Condensed, Horizontal/Vertical, amounts in rupees/thousands/lakhs/crores, expand all levels, percentages, zero balances, gross profit, transfer profit to capital), two-sided statement from `meta.statement` (side by side on tablets, stacked on phones), tap a ledger to open it; PDF/Excel follow the options | P0 | 🟨 | 90 % | `final_statement.dart`, `final_statement_view.dart`; unit + widget tests; verify on device after web PR 25 is live |
| APP-RPT-11 | Rename P&L / Balance Sheet format labels so they use no other software brand name (Akash 21 Dec; web T-213): chips **Standard** / **Amount-first**, "Standard T-format options", statement subtitle "Standard T-format" / "Amount-first T-format". API `style=tally|miracle` unchanged. Akash 21 Dec ("Rename tally word"): sales export is now "Export sales (XML)" with "Voucher type", "XML file ready", file `Sales-XML-…` (matches web) | P0 | 🟨 | 90 % | Labels only. Invoice design names come from `GET /invoice-templates` (web renames them). |
| APP-RPT-12 | Ledger statement PDF in two more layouts (Akash 25 Dec, sample PDFs; web T-281): **Traditional** (Date, To/By Particulars, Narration, Vch Type, Vch No., Debit, Credit, totals carried over to the next page) and **Memo style** (credit and debit sides, bill number under each bill, closing balance on the smaller side). Ledger report export sheet has "PDF layout" chips (Company default / Standard / Traditional / Memo style) sent as `style=standard|tally|miracle`; Invoice design screen has the company default (`ledger_print_style`) | P0 | 🟨 | 90 % | `ledger_pdf_layout.dart`; widget test `ledger_pdf_layout_test.dart`; server draws the PDF; verify on device after web PR is live |
| APP-UI-01 | Reports-menu look on every screen (Akash 18 Dec, sample approved): shared `core/widgets/ui.dart` (SectionTitle dot headings, OutlineCard, IconBadge, MenuTile, TileGrid, StatusPill); Masters/Vouchers menus as tiles in sections; dashboard KPI and quick-action cards outlined with tinted icons; every paged list row is an outlined card; white totals bar; cards radius 14. Rule: colour only on icons, dots, thin borders and text, never a filled box | P0 | 🟨 | 90 % | Verify on device |
| APP-UI-02 | Receipt/voucher view redesign (sample approved): header card (type pill, party, big amount, received in/mode, amount in words), "Settled against" bills, items, details, ledger postings in Tally order | P0 | 🟨 | 90 % | Needs web PR with names in `GET /{type}/{id}`; widget test with `test/fixtures/receipt_detail.json` |
| APP-HIS-01 | History (Akash 18 Dec): no History tabs on voucher, client/supplier/ledger, product or group screens; **History** is in the ⋮ menu and opens a History page: who created / edited / cancelled / deleted, when, and each changed field old → new (voucher lines too). Client/supplier invoices list moved to ⋮ → Sales invoices / Purchases | P0 | 🟨 | 90 % | `features/history`; API `GET /vouchers/{id}/history`, `GET …/{id}/audit` (web PR 24); widget tests `history_screen_test`, `voucher_detail_test` |
| APP-UI-03 | Reports-menu look on the remaining screens (Akash 18 Dec): client/supplier/ledger, product and group details (header card + dot sections), Settings menu, financial years, numbering, invoice design, GST & stock, backup, import, profile. New shared widgets `InfoSection`, `CardSection`, `NavRow`, `DetailHeader` in `core/widgets/ui.dart` | P0 | 🟨 | 90 % | Verify on device |
| APP-UI-04 | Fixes from Akash's 21 Dec list: (1) client/supplier **Outstanding** and **Statement** tabs in the Reports look (summary card, outlined row cards, totals bar). They were also reading the wrong field names: Outstanding now reads `bill_no`, `bill_date`, `pending`, `meta.total_pending`; Statement reads the running balance text and `meta.totals` (opening, debit, credit, closing). (2) The totals bar keeps clear of the + (new) button, so totals are never hidden. (3) Only Light and Dark themes; old saved themes fall back to Light. (4) Adding an item to a sales bill fills the product's description (editable; typed text is kept when switching product), and the description shows in the product picker and on the bill's item lines. (5) Dashboard Total purchase shows the server's register total with the debit-note line under it (tile `sub`). Shared widgets `SummaryCard`, `AmountCard` in `core/widgets/ui.dart` | P0 | 🟨 | 90 % | Verify on device; tests `party_tabs_test.dart`, `theme_test.dart` |
| APP-UI-05 | Every date field can be typed as DD-MM-YYYY as well as picked from the calendar button (`DateField` in `core/widgets/fields.dart`). Short forms work (`5/1/26`, `05012026`, `5-1` for this year) and are written out in full when leaving the box; a date that does not exist or is outside the allowed range shows a message and blocks Save. Same formats as the web (T-148). Parser `core/validators/date_text.dart` | P0 | 🟨 | 90 % | Verify on device; tests `date_text_test.dart`, `date_field_test.dart` |
| APP-ACR-01 | ★ accounting reports wired (day book, cash, bank, ledger book, TB, P&L, BS, receivable/payable, GST input/output) | P0 | 🟨 | 90 % | Code done; verify on staging (phase 7); `15_accounting_reports.md` |
| APP-ACR-02 | TB / P&L / BS special two-column layouts | P0 | 🟨 | 90 % | Code done; verify on staging (phase 7) |
| APP-ACR-03 | Registers (voucher, journal, payment, receipt, CN, DN), group summary, bill-wise, cash flow | P1 | 🟨 | 90 % | Code done; verify on staging (phase 7) |

## Settings, export, import

| ID | Task | Pri | Status | Progress | Notes |
|---|---|---|---|---|---|
| APP-SET-01 | Settings menu + FY management | P0 | 🟨 | 90 % | Code done; verify on staging (phase 7); `16_settings.md` |
| APP-SET-02 | Numbering series | P0 | 🟨 | 90 % | Code done; verify on staging (phase 7) |
| APP-SET-03 | Invoice format & customization | P0 | 🟨 | 90 % | Code done; verify on staging (phase 7) |
| APP-SET-04 | GST config, round-off, allow negative stock (default off) | P0 | 🟨 | 90 % | Code done; verify on staging (phase 7) |
| APP-SET-05 | About, legal links, theme | P0 | 🟨 | 80 % | About + support email done; legal URLs need OWN-04 |
| APP-SET-06 | Backup info screen | P1 | 🟨 | 90 % | Code done; verify on staging (phase 7) |
| APP-SET-07 | Month lock (Akash 24 Dec): Settings → Month lock; bills of a locked month open read-only until the owner or an Aristo admin unlocks | P0 | 🟨 | 90 % | Web T-227; `month_lock_screen.dart`, `16_settings.md` |
| APP-PUR-07 | Purchase bill from the supplier's PDF (Akash 25 Dec): choose the PDF, check and correct supplier, bill no., dates and lines, save as a purchase; new supplier and products are added | P1 | 🟨 | 90 % | Web T-247 (live); `purchase_from_pdf_screen.dart`; `10_purchase.md`; test `purchase_from_pdf_test.dart` |
| APP-PUR-08 | Charges on a purchase (loading, freight, packing) go to an expense ledger, not to a product: from the PDF and typed by hand (Akash 25 Dec) | P1 | 🟨 | 90 % | Web T-273; `purchase_from_pdf_screen.dart`, `item_voucher_form.dart`; `10_purchase.md`; not tried on a phone |
| APP-IMP-01 | Excel import (clients, suppliers, products, ledgers) | P0 | 🟨 | 90 % | Code done; verify on staging (phase 7); `18_import.md`; Akash: needed before launch for verifying |
| APP-IMP-03 | Import follow-up (Akash 22 Dec): commit sends the on-screen `mode` / `on_existing`; when names already exist the screen offers **Import and update N existing** or **Import N new only**; result shows New / Updated / Skipped and a message | P0 | 🟨 | 90 % | Needs web T-147 (API commit body); tests `import_screen_test.dart` |
| APP-IMP-02 | Import sales (XML) (Akash 24 Dec): Sales list menu and Settings → **Import sales (XML)**; pick an XML export of sales vouchers (Tally's layout), see every bill (number, client new/existing, items, total in file vs here, notes) and the new clients/products, then **Import N bills**. Bills keep their numbers; numbers already in the books are skipped (server) | P1 | 🟨 | 90 % | Needs web T-217 (`imports` with `type=sales_xml`); `sales_xml_import_screen.dart`; tests `sales_xml_import_test.dart` |
| APP-IMP-04 | Import XML and Export XML for masters and every kind of entry, not only sales bills (Akash 25 Dec, "Import and export all type of XML") | P1 | 🟨 | 90 % | Web T-272; `books_xml_export_screen.dart`, `sales_xml_import_screen.dart`; tests `books_xml_test.dart`; verify on a phone |
| APP-BNK-01 | Bank Book menu (Akash 25 Dec): Vouchers → Accounting → **Bank Book**, all bank transactions, filter by bank account only, the bank's text under each entry | P1 | 🟨 | 90 % | Web T-231; `bank-book` report; `15_accounting_reports.md` |
| APP-BNK-02 | Import bank statement PDF (Akash 25 Dec): button in the Bank Book for the main admin and group admins only (`can_import_bank_statements`); choose account and PDF, password asked only when the saved patterns do not open it, check entries and ledgers, save as receipts and payments | P1 | 🟨 | 90 % | Needs web T-231 (`bank-statements`); `features/bank`, `18_import.md`; test `bank_statement_test.dart`. Not tried with a real statement yet |
| APP-BNK-03 | Search in a bank statement, select all entries found and give them one ledger, before or after saving (Akash 25 Dec) | P1 | 🟨 | 90 % | Web T-231 `PUT bank-statements/{id}/lines`; `18_import.md`; test `bank_statement_test.dart` |
| APP-MNU-01 | New menu (Akash 24 Dec, nine headings, same as web): tabs Dashboard, Masters, **Billing** (sales, purchase, credit/debit note with stock, accounting vouchers), Reports (Reports, Admin report, GST utility, Financial report) and **Tools**. Credit and debit notes with and without stock are separate lists and forms. Six new reports: supplier-wise, product-wise and monthly purchase, GST ITC and GST output registers, stock categories register | P0 | 🟨 | 90 % | Web T-236..T-238; `menus.dart`, `kReportMenu`; test `menu_test.dart` |
| APP-MNU-02 | Menu sections open and close with a tap and stay that way; Cash book and Bank book in Billing → Accounting voucher too (Akash 25 Dec) | P1 | 🟨 | 90 % | Web T-271; Replaced by APP-MNU-03; test `menu_test.dart` |
| APP-MNU-03 | One **Menu** tab with the same nine sections as the web, exactly Akash's list, one open at a time; the rest under Other; tabs Dashboard, Menu, Account (Akash 25 Dec). Replaces the tabs of APP-MNU-01 and the folding of APP-MNU-02 | P1 | 🟨 | 90 % | Web T-280; `menus.dart`, `menu_screen.dart`; test `menu_test.dart` |
| APP-SET-09 | Data Export Excel: masters and entries as one Excel file | P1 | 🟨 | 90 % | Web T-280; `excel_export_screen.dart`, `16_settings.md` |
| APP-NDC-01 | Delivery challan, proforma invoice, purchase challan (Akash 24 Dec menu): list, form, detail, PDF | P1 | 🟨 | 90 % | Web T-240; `20_challans_stock_expense.md`; test `new_documents_test.dart` |
| APP-NDC-02 | Make a bill from open challans / a proforma ("Add from challan or proforma", "Make sales bill", "Not billed yet" filter) | P1 | 🟨 | 90 % | Web T-240; `source_picker.dart` |
| APP-NDC-03 | GST expenses voucher and fixed asset GST voucher, input tax credit on / off | P1 | 🟨 | 90 % | Web T-242 |
| APP-NDC-04 | Stock voucher: goods in or out with a reason | P1 | 🟨 | 90 % | Web T-241; `stock_voucher_form.dart` |
| APP-SMN-01 | Salesmen master, salesman on sales bills, salesman-wise sales | P1 | 🟨 | 90 % | Web T-239; `tax_and_salesmen_screens.dart` |
| APP-GRT-01 | GST tax masters: the company's own rates, 40 % included | P1 | 🟨 | 90 % | Web T-246; `tax_and_salesmen_screens.dart` |
| APP-GSR-01 | GSTR-1 (monthly, IFF), GSTR-3B, GSTR-2A / 2B matching with the portal file | P1 | 🟨 | 90 % | Web T-243; `21_gst_portal.md`. Files not yet tried on the GST portal |
| APP-EWB-01 | E-way bill: generate, cancel, register, print, login details | P1 | 🟨 | 90 % | Web T-245; `features/gst_portal`, `21_gst_portal.md`. Portal files, not a direct connection; not yet tried on the portal |
| APP-EIN-01 | E-invoice: generate, cancel, register, login details | P1 | 🟨 | 90 % | Web T-245; same notes as APP-EWB-01 |
| APP-SET-08 | Company and yearly backup, restore as a new company | P1 | 🟨 | 90 % | Web T-244; `backup_screen.dart`, `16_settings.md` |
| APP-GRP-04 | Fix: accounting groups all showed "Assets" and a new top-level group was saved with the wrong nature; the app now uses the server's names (asset, liability, income, expense) | P1 | 🟨 | 90 % | `GroupNature.key`; test `new_documents_test.dart` |

## TST & RELEASE

| ID | Task | Pri | Status | Progress | Notes |
|---|---|---|---|---|---|
| APP-TST-01 | Unit tests: calculator (shared vectors), validators, money | P0 | ✅ | 100 % | `TESTING.md` |
| APP-TST-02 | Contract tests for each repository | P0 | ⬜ | 0 % | |
| APP-TST-03 | Widget tests for key forms | P0 | 🟨 | 30 % | Login form test; more forms in phase 7 |
| APP-TST-04 | E2E critical journeys on staging | P0 | 🟨 | 60 % | Live API test passes (data layer); device UI run left |
| APP-REL-01 | Android release build + internal testing track | P0 | 🟨 | 50 % | `play-store-release.yml`: tag containing `release-production` → signed AAB → Play internal testing. First upload by hand in Play Console |
| APP-REL-02 | iOS build + TestFlight | P0 | ⬜ | 0 % | |
| APP-REL-03 | Store submission (both) | P0 | ⬜ | 0 % | |

## ADM — Platform admin in the app (Akash, 16 Dec)

Same pages as the web admin panel. API agreed with the web thread (`/admin/*`, `is_platform_admin`, impersonation).

Coded 16 Dec (90 %): admin area (`lib/features/admin`), impersonation in `SessionController`. "Log out" while viewing a subscriber returns to the admin; an expired 2 h impersonation token also returns to the admin. Goes to 100 % once verified against the live web API.

| ID | Task | Pri | Status | Progress | Notes |
|---|---|---|---|---|---|
| APP-ADM-01 | Admin login: detect `is_platform_admin`, open the admin area instead of company setup | P0 | 🟨 | 90 % | |
| APP-ADM-02 | Admin dashboard: platform stats tiles | P0 | 🟨 | 90 % | `GET /admin/stats` |
| APP-ADM-03 | Subscribers list (search, status filter, deletion requested) + detail (users, companies, vouchers) | P0 | 🟨 | 90 % | `GET /admin/accounts[/{id}]` |
| APP-ADM-04 | Add subscriber (owner name, business, email, mobile, password optional → set-password email, plan) | P0 | 🟨 | 90 % | `POST /admin/accounts` |
| APP-ADM-05 | Suspend / reactivate subscriber | P0 | 🟨 | 90 % | |
| APP-ADM-06 | Removed (Akash, 25 Dec): managed on the web only | – | – | – | APP-PLN-01 |
| APP-ADM-07 | Impersonate subscriber (admin token kept safely, banner while impersonating, exit back to admin) | P0 | 🟨 | 90 % | `POST /admin/accounts/{id}/impersonate`, `POST /auth/impersonation/end` |
| APP-ADM-08 | Switch subscriber from the header while impersonating | P0 | 🟨 | 90 % | |
| APP-ADM-09 | Admin: locked months on the subscriber page with Unlock | P0 | 🟨 | 90 % | `GET/DELETE /admin/accounts/{id}/month-locks` |

## UPD — Force app update (Akash, 16 Dec)

Admin marks an app version "update required"; that version then shows only the Update page. API agreed with the web thread.

| ID | Task | Pri | Status | Progress | Notes |
|---|---|---|---|---|---|
| APP-UPD-01 | Version check at startup and on resume; `X-App-Platform` / `X-App-Version` on every request; any 426 `UPDATE_REQUIRED` blocks | P0 | 🟨 | 90 % | `GET /app/version-check` (public) |
| APP-UPD-02 | Blocking "Update app" page (store link, message, check again) | P0 | 🟨 | 90 % | Play Store link by default |
| APP-UPD-03 | Admin: App versions page (add, mark/unmark update required, edit, delete) | P0 | 🟨 | 90 % | `/admin/app-versions` |

## Batch 17 Dec (Akash)

| ID | Task | Pri | Status | Progress | Notes |
|---|---|---|---|---|---|
| APP-NEW-01 | Show the current ledger balance when a ledger is picked (party, cash/bank, sales ledger, journal lines) + balances in pickers | P0 | 🟨 | 90 % | `GET /ledgers/{id}/balance` |
| APP-NEW-02 | Delete option for every voucher type (with confirmation; cancel stays) | P0 | 🟨 | 90 % | `DELETE` per-type path; RULES §3.2 changed |
| APP-NEW-03 | Payment QR on bills from the UPI ID in Invoice design (Akash 25 Dec: QR image upload removed) | P0 | 🟨 | 90 % | `upi_id` setting; web T-265 |
| APP-NEW-04 | Bug: default invoice design not used for View / Share / copies | P0 | 🟨 | 90 % | App now sends the company default `format` |
| APP-NEW-05 | Totals in every list and grid + rule (RULES §2.9) | P0 | 🟨 | 90 % | `meta.totals`; `TotalsBar` |
| APP-NEW-07 | Bug: after logout/impersonation the old account's company list stayed cached (tap did nothing until app restart) | P0 | 🟨 | 90 % | companiesProvider now rebuilds per user |
| APP-NEW-06 | Group admin role: role-aware admin area, Group admins page (super only), owner shown on subscribers | P0 | 🟨 | 90 % | `admin_role`, `/admin/admins` |
| APP-SAL-11 | Editable line amount (Akash 22 Dec, for rounding): the line editor has **Amount (before GST)**; typing it works the rate back at 4 dp (`GstCalculator.rateForTaxable`), typing qty, rate or discount updates it. Rate field takes 4 decimals and is sent with 2–4 (`formatRate`) | P1 | 🟨 | 90 % | Web T-214 (same rule on the web form) |
| APP-USR-01 | Roles decide which screens, reports and buttons a user gets (web T-201, Akash 25 Dec) | P0 | 🟨 | 90 % | `core/auth/access.dart`; module 22 |
| APP-USR-02 | Users screen for the owner: add, edit, turn off, remove, password link | P0 | 🟨 | 90 % | `/users` |
| APP-USR-03 | Roles screen for the owner | P0 | 🟨 | 90 % | `/roles` |
| APP-USR-04 | Assign companies to users, one or more; a user opens only those (web T-276, Akash 25 Dec) | P0 | 🟨 | 90 % | `users_screen.dart`, `app_context.dart` |
| APP-USR-05 | One login for companies of several subscribers: list after login, switch, rights per company; add user without password, mobile required (web T-279, Akash 25 Dec) | P0 | 🟨 | 90 % | `access.dart`, `company_screens.dart`, `users_screen.dart` |
| APP-PLN-01 | No word about plans anywhere in the app, admin area included; screens the account does not have are left out silently (Akash 25 Dec, web T-277) | P0 | 🟨 | 90 % | `unavailable` of `/auth/me`; `routeFeatures`; a test looks for the words |

## Post-launch / later (P2) — see `docs/modules/19_future_roadmap.md`
Offline SQLite sync · thermal/Bluetooth printer · barcode · direct e-invoice / e-way bill connection ·
contra voucher.

## Notes log
- 2026-12-25: APP-PLN-01 no word about plans in the app (web T-277).
- 2026-12-25: APP-USR-01..03 users with roles and permissions (web T-201).
- 2026-12-25: APP-USR-04 companies assigned to users (web T-276).
- 2026-12-25: APP-MNU-03 Menu tab as Akash's list, one section open at a time; APP-SET-09 Data Export Excel (web T-280).
- 2026-12-25: APP-USR-05 one login across subscribers (web T-279).
- 2026-12-25: APP-MNU-02 collapsible menu sections, Cash book and Bank book in Billing (web T-271).
- 2026-12-25: APP-PUR-07 purchase bill from the supplier's PDF (web T-247).
- 2026-12-25: APP-PUR-08 charges on a purchase go to an expense ledger (web T-273).
- 2026-12-25: APP-NDC-01..04, APP-SMN-01, APP-GRT-01, APP-GSR-01, APP-EWB-01, APP-EIN-01, APP-SET-08: the missing items of the new menu (web T-239..T-246). APP-GRP-04 group nature fix.
- 2026-12-25: APP-IMP-04 Import XML and Export XML for masters and every kind of entry (web T-272).
- 2026-12-25: APP-MNU-01 new menu with nine headings; items Akash listed that do not exist yet appear once built (web T-239..T-246).
- 2026-12-25: APP-BNK-03 search, select all and one ledger for many bank statement entries.
- 2026-12-25: APP-BNK-01 Bank Book menu and APP-BNK-02 bank statement import for admins (web T-231).
- 2026-12-25: APP-SET-07 the business owner can unlock a month too (web T-227, server setting).
- 2026-12-24: APP-SAL-13 bill number can be changed; APP-SET-07 / APP-ADM-09 month lock, unlocked by an admin (web T-226, T-227). The server says who may unlock (`meta.can_unlock`).
- 2026-12-24: APP-CLI-05 Fetch button in GSTIN fields (web T-222).
- 2026-12-24: APP-IMP-02 Import sales (XML) screen with a preview of every bill (web T-217).
- 2026-12-22: APP-UI-05 date fields can be typed (DD-MM-YYYY) as well as picked (web T-148, web PR #34).
- 2026-12-22: APP-SAL-11 line amount before GST is editable in the line editor and sets the rate (4 dp); rates now go to the API with up to 4 decimals (web T-214).
- 2026-12-25: APP-RPT-12 ledger PDF layouts Traditional / Memo style, picked in the export sheet or as the company default (web T-281, setting `ledger_print_style`).
- 2026-12-22: APP-SAL-12 Client required on every sales bill (no cash sale without a client); server enforces the same (web T-215).
- 2026-12-22: APP-IMP-03 import asks update-or-new beside the preview and shows the result (web T-147).
- 2026-12-21: APP-RPT-11 format labels renamed (Standard / Amount-first T-format) so no chip or title uses another software's brand; style codes unchanged; sales export renamed "Export sales (XML)" (file `Sales-XML-…`). Web T-213 renames invoice designs to "Traditional (boxed, A4)" and "Memo style (A4)".
- 2026-12-21: APP-UI-04 Outstanding/Statement tabs in the new look (and reading the API's field names), totals bar clear of the + button, only Light and Dark themes (web side in web PR #28); item description filled when adding a product to a bill.
- 2026-12-18: APP-HIS-01 History in the ⋮ menu with old → new values; APP-UI-03 new look on detail and settings screens.
- 2026-12-18: APP-AUTH-10 password self-service + mobile required/unique at sign-up (server rule).
- 2026-12-18: APP-UI-01/02 theme and receipt view (Akash approved samples). New screens should use `core/widgets/ui.dart`; do not fill cards with colour.
- 2026-12-18: APP-RPT-10 Tally / Miracle P&L and Balance Sheet with all options (server sends `meta.statement`, params `style, detail, layout, expand, percent, show_zero, scale, gross_profit, profit_to_capital`).
- 2026-12-18: APP-RPT-06 report fixes. Server PDF/Excel no longer print summary boxes and name the party/ledger filter in the header; the app's own summary card stays.
- 2026-12-17: Play Store release pipeline (Akash). `.github/workflows/play-store-release.yml` runs on any tag containing `release-production` (e.g. `v1.0.0-release-production`): analyze, test, signed AAB (fails on a debug signature), release notes, upload to the internal testing track. versionCode = minutes since 2020-01-01, versionName = x.y.z from the tag or pubspec. Reusable for other apps: `.claude/skills/play-store-release/SKILL.md`.
- 2026-12-17: APP-RPT-05 reports redesign. The server now sends `meta.summary` (headline figures) and `meta.row_count`; the app falls back to the main column total when a server has no summary. Pinned reports are kept on the device (`shared_preferences` key `pinned_reports`).
- 2026-12-16: APP-SAL-10 Tally sales XML export added to the sales invoices list (Akash asked for the web feature in the app). Uses `GET /exports/tally-sales`; save uses `file_picker`'s save dialog (already a dependency), share uses `share_plus`.
- 2026-12-15: Phase 7 started. `test/live/live_api_test.dart` runs the app's data layer against the live API
  (login, company, settings, numbering, masters, purchase/sales with calculate + idempotent replay, negative
  stock block, receipt against bill, payment, journal, credit note, duplicate, share link, 3 PDF designs,
  cancel, every report, dashboard, import upload): 10/10 pass. Fixed mismatches found: ledger filters
  (`group_key`), payment modes (cash/bank/upi/cheque), settings keys, numbering fields, company
  `books_begin_date`, dashboard tiles list, `/calculate` totals, paging over 100 rows. Device UI pass still to do.
- 2026-12-15: All P0 screens coded (PR #2): auth, company/FY, masters, 7 voucher types, 34 reports, dashboard,
  settings, Excel import. 🟨 90 % = code done, waiting for the live API to verify (phase 7). Deviations:
  models use hand-written `fromJson` (no freezed codegen); l10n files deferred; JSON field names aligned
  with the web repo DB columns (hsn_sac, sales_rate, min_stock_alert, opening_type, voucher_number,
  main_ledger_id, reference_no/date, one `items[]` array for all voucher types).
- 2026-12-15: Akash confirmed: Tally-way cancel/edit, negative stock as company setting (default off), no free-plan limits now, Excel import before launch.
- 2026-12-15: Docs created. API conventions agreed with the web/API docs thread (see
  `docs/API_CONTRACT.md`). No code written.
