# 09 — Sales Invoice (Sales Voucher)

**Phase:** Launch · **Tasks:** APP-SAL-01…10 · **API:** `/companies/{c}/sales-invoices`

Sales billing and the Sales Voucher are **one document**: saving an invoice posts the sales
voucher automatically (server). There is no separate disconnected entry.

## Header fields
Invoice No. (auto series, preview from `next-number`, final from server) · Invoice Date * ·
Client (Customer Ledger) * · Sales Ledger (default "Sales") · Place of Supply * (defaults to
client state) · Reverse Charge (Yes/No) · Payment Terms / Due date (from credit days) ·
Narration · Invoice format/template (default from settings).

Client is required on every sales bill (Akash 22 Dec, APP-SAL-12): the form says "Choose a client for this sales bill." and the
server refuses a create or edit without `party_ledger_id`. There is no cash sale without a client and no Cash customer
name / Mobile fields any more; for walk-in sales, make a client such as "Cash". Old bills saved without a client still open;
editing one asks for a client before it saves.

## Line fields
Product * · HSN (auto) · Qty * · Unit (auto) · Rate * (default sales rate) · Discount % ·
Taxable (calc) · GST % (default product rate, editable) · CGST · SGST · IGST · Line Total.
Amount (before GST) can also be typed, e.g. to round the line: the rate is worked back from it at 4 dp
(`GstCalculator.rateForTaxable`, same rule as the web, T-214). Same line editor for purchase and notes.

## Footer
Total Qty · Taxable · CGST · SGST · IGST · Round Off · **Grand Total** · Amount in words ·
Rate-wise tax summary.

## Calculation
Live preview via `GstPreviewCalculator` per `docs/GST_AND_ACCOUNTING_RULES.md`; optional
`POST /calculate` before save. After save, the server's values are displayed.

## Screens & actions
- Invoice list: search (no./client), filters (date range, status Active/Cancelled, client),
  totals bar.
- Invoice form (create/edit) — mobile-friendly line editor (bottom sheet per line), tablet
  table layout.
- Invoice detail: header, lines, tax summary, ledger postings (read-only), audit history.
- Actions: **Edit · View PDF · Share (WhatsApp) · Print · Duplicate · Cancel**.
  - Duplicate → `POST /{id}/duplicate` returns unsaved payload → opens new form with today's date.
  - Cancel → confirm dialog explaining effect → `POST /{id}/cancel`.
  - Share → download PDF and open share sheet (WhatsApp preferred); fallback
    `POST /{id}/share-link` to send a link in a text message.

## Export sales (XML) (APP-SAL-10; renamed in APP-RPT-11)
Sales invoices list → ⋮ menu → **Export sales (XML)**, same as the web panel's button. The XML is Tally's import format, but labels don't name Tally (Akash 21 Dec).
- Asks for **From**, **To** (default: the active financial year) and **Voucher type**
  (default `Sales`; the sales voucher type name in the user's Tally company, e.g. `Sales Online`).
  The list's From/To filters, when set, prefill the dates.
- The app checks To ≥ From and at most 400 days; the server checks again and answers `422` with a
  message (e.g. no posted sales invoices in the period), shown as a snackbar.
- Downloads `GET /companies/{c}/exports/tally-sales?from&to&voucher_type` to a temp file named
  `Sales-XML-{Company}-{from}-to-{to}.xml`, then offers **Save to phone** (system "save as") or
  **Share** (email, WhatsApp, Drive…).
- The file holds posted (not cancelled) sales invoices plus the ledgers, stock items and units they
  use; the user imports it in Tally via Gateway of Tally → Import → Transactions. The server builds
  it (web task T-105); the app does no XML work.

## Rules
- Number unique per company per FY (server). App never builds the final number.
- Stock reduces automatically (server). If qty > available stock: block
  save when the company's *allow negative stock* setting is off (default); only warn when on.
- Inter/intra decided by Place of Supply vs company state.
- Cancelled invoices: read-only, watermark "CANCELLED" on PDF, excluded from reports.
- Editing an invoice in a locked FY → 422/409 `FY_LOCKED` message.
- `client_uuid` per new form (idempotent save).

## History (APP-HIS-01)
The voucher view has no History tab; ⋮ → History lists created / edited / cancelled entries with user, time and each changed field and line (`GET /vouchers/{id}/history`).

## Bill number (APP-SAL-13)
**Bill no.** is the first field of the form. Empty on a new bill = the next automatic number. On an edit it holds the current number and can be changed. At most 16 letters, digits, `/` and `-`; the server refuses a number already used. The other vouchers have the same field as **Voucher no.**
