# AI_KNOWLEDGE — Index & Key Facts for AI Assistants

Start here after `CLAUDE.md`. This file points to every document and summarises the facts an
AI must know before touching this repo.

## 1. Document index

| File | What it contains | Read when |
|---|---|---|
| [CLAUDE.md](CLAUDE.md) | Entry point for Claude / AI sessions | Every session |
| [RULES.md](RULES.md) | Mandatory process, product, accounting, code and AI rules | Every session |
| [STANDARDS.md](STANDARDS.md) | Toolchain, packages, folder layout, naming, UI, git, Definition of Done | Before writing code |
| [ARCHITECTURE.md](ARCHITECTURE.md) | System context, decisions, layers, core components, routes, flavors | Before adding a module or core piece |
| [SECURITY.md](SECURITY.md) | Token storage, transport, device data, privacy, store requirements | Auth, networking, files, release |
| [TESTING.md](TESTING.md) | Test pyramid, coverage, GST vectors, E2E journeys, release checklist | Every task |
| [PLAN.md](PLAN.md) | Phase order of development (task-wise, no dates) | Choosing the next task |
| [TASKS.md](TASKS.md) | All tasks with priority, status, progress, notes; dependencies & owner inputs | Before and after every task |
| [docs/API_CONTRACT.md](docs/API_CONTRACT.md) | API conventions & endpoint list (web repo is source of truth) | Any data/repository work |
| [docs/GST_AND_ACCOUNTING_RULES.md](docs/GST_AND_ACCOUNTING_RULES.md) | Tax decision, rounding, totals, postings, validation formats | Any money/tax/voucher work |
| [docs/modules/README.md](docs/modules/README.md) | Module index | Pick a module |
| docs/modules/01–19 | Per-module fields, screens, rules, API, phase | The module you are working on |

Related repo: `akashramolia/billing_gst_web_api` (Laravel + MySQL backend, web admin panel and
customer panel). Its docs define the API and server-side accounting engine.

## 2. Product facts

- Product: **Aristo: Billing & GST** — SaaS GST billing + Tally-style double-entry accounting
  for Indian businesses. Owner: Akash. Published under Akash's own Play Store / App Store accounts.
- This repo: Flutter app (Android + iOS) for **subscribers** (business owners). Same features
  as the web customer panel. End clients of subscribers never log in.
- Backend: Laravel REST API + MySQL on Hostinger shared hosting at `aristo.org.in/billing/api/v1`.
  No Firebase.
- v1 decisions: free plan only (design for future plans), no trial/payments, email+password
  login, multi-company per subscriber, no per-user permissions, online-only, FIFO stock,
  selectable invoice formats, WhatsApp share, daily server backups. Work is tracked by task order (see `PLAN.md`), not by dates.
- Later: offline SQLite sync, thermal/Bluetooth printer, barcode, e-Invoice/e-Way Bill, GSTR-1,
  multi-user, composition/TCS/TDS/cess/batch, Tally import (P2). Excel import is needed **before launch**.

## 3. Rules an AI must never break

1. Work only on tasks in `TASKS.md`, in `PLAN.md` order; ask before adding scope.
2. Server is authoritative for tax, numbering, postings, stock, reports.
3. Money is `Decimal`, never `double`.
4. Posted vouchers are cancelled, never deleted; creates are idempotent via `client_uuid`.
5. Σ Debit = Σ Credit always; block unbalanced journals.
6. Intra-state → CGST+SGST; inter-state → IGST, by Place of Supply vs company state.
7. Token only in secure storage; never log secrets/PII.
8. Never invent endpoints; record needs in `TASKS.md` dependencies.
9. Update `TASKS.md` + module doc in the same PR as the code.

## 4. Glossary

| Term | Meaning |
|---|---|
| Subscriber | A business account using the SaaS (logs in to app/web) |
| Company | A legal business under a subscriber; has its own GSTIN, books, numbering |
| FY | Financial year, 1 April – 31 March, e.g. `2026-27` |
| GSTIN | 15-char GST identification number; first 2 digits = state code |
| Place of Supply (POS) | State where supply is made; decides CGST+SGST vs IGST |
| CGST / SGST / IGST | Central / State / Integrated GST |
| HSN / SAC | Goods / services classification codes |
| Ledger | An account (party, sales, cash, bank, tax…) under an accounting group |
| Voucher | Accounting document: Sales, Purchase, Payment, Receipt, Journal, Credit Note, Debit Note |
| Sundry Debtors / Creditors | Groups for customers / suppliers |
| Bill-wise adjustment | Allocating a receipt/payment against specific invoices |
| Round off | Adjustment to make grand total a whole rupee |
| RCM | Reverse charge mechanism |

## 5. Decision log

| Date | Decision | By |
|---|---|---|
| 2026-12-15 | Laravel + MySQL backend replaces Firebase; Flutter app is API client | Akash |
| 2026-12-15 | SaaS, free plan only, multi-company, email/password, no per-user perms | Akash |
| 2026-12-15 | v1 online-only; offline sync later | Akash |
| 2026-12-15 | Separate repos: `billing_gst_web_api`, `billing_gst_app` | Akash |
| 2026-12-15 | PDFs/XLSX generated server-side; app downloads/prints/shares | Docs proposal |
| 2026-12-15 | Riverpod + go_router + Dio + freezed + decimal | Docs proposal |
| 2026-12-15 | API conventions agreed between app and web docs (`docs/API_CONTRACT.md`) | Docs proposal |
| 2026-12-15 | Android package / iOS bundle ID = `billing.aristo.org` | Akash |
| 2026-12-15 | Cancel/edit Tally way: cancelled voucher keeps number, postings stop counting | Akash |
| 2026-12-15 | Negative stock: company setting, default off (block sale beyond stock) | Akash |
| 2026-12-15 | No free-plan limits for now (keep reading limits from API for future) | Akash |
| 2026-12-15 | Excel import required before launch | Akash |
| 2026-12-15 | Three invoice designs at launch: Classic, Modern, Compact | Akash |
