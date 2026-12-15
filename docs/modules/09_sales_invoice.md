# 09 — Sales Invoice (Sales Voucher)

**Phase:** Launch · **Tasks:** APP-SAL-01…09 · **API:** `/companies/{c}/sales-invoices`

Sales billing and the Sales Voucher are **one document**: saving an invoice posts the sales
voucher automatically (server). There is no separate disconnected entry.

## Header fields
Invoice No. (auto series, preview from `next-number`, final from server) · Invoice Date * ·
Client (Customer Ledger) * · Sales Ledger (default "Sales") · Place of Supply * (defaults to
client state) · Reverse Charge (Yes/No) · Payment Terms / Due date (from credit days) ·
Narration · Invoice format/template (default from settings).

## Line fields
Product * · HSN (auto) · Qty * · Unit (auto) · Rate * (default sales rate) · Discount % ·
Taxable (calc) · GST % (default product rate, editable) · CGST · SGST · IGST · Line Total.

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

## Rules
- Number unique per company per FY (server). App never builds the final number.
- Stock reduces automatically (server). If qty > available stock: block
  save when the company's *allow negative stock* setting is off (default); only warn when on.
- Inter/intra decided by Place of Supply vs company state.
- Cancelled invoices: read-only, watermark "CANCELLED" on PDF, excluded from reports.
- Editing an invoice in a locked FY → 422/409 `FY_LOCKED` message.
- `client_uuid` per new form (idempotent save).
