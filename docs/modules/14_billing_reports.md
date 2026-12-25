# 14 — Billing, GST & Stock Reports

**Phase:** Launch (★ = launch set) / Post-launch · **Tasks:** APP-RPT-01…12 ·
**API:** `GET /companies/{c}/reports/{key}`

All reports use one generic **ReportScreen** (filters → table/summary → export). Every report
supports date range, month, FY filters and **PDF + Excel export** (server-generated).

**Layout (APP-RPT-05, Akash approved the sample 17 Dec):**
- Menu: search box, ★ pinned reports (long-press a tile or tap the star on a report), tiles grouped as in the web sidebar
  (`kReportMenu`: Reports, Admin report, GST utility, Financial report; Akash 24 Dec).
- Report: chip row (period chip opens a sheet with Today / Yesterday / This week / This month / Last month /
  This quarter / This FY + From/To; "As on" chip for balance reports; group-by, Monthly and party/product
  filters), blue summary card from `meta.summary` (main figure big, up to 3 more), then one card per row:
  title, main amount on the right (Dr/Cr for books), details line, non-zero figures, share bar. Grouped
  reports (TB, P&L, BS) show indented lines. Search and sort run on the loaded rows (sort only on flat lists).
- Tablet (≥ 700 px): striped table with a navy totals row.
- Bottom bar: main total (tap for all totals) + PDF / Excel. Download icon: PDF, Excel, Share PDF.

| Report | Key | Filters | Phase |
|---|---|---|---|
| Sales Register — daily / monthly / yearly / date-wise | `sales-register` (`group_by=day|month|year`) | date, month, FY | ★ |
| Customer-wise Sales Register | `sales-register-customer` | + client | ★ |
| Product-wise Sales Register | `sales-register-product` | + product, category | ★ |
| Monthly Sales Summary (no. of invoices, qty, taxable, CGST, SGST, IGST, total GST, amount) | `sales-summary-monthly` | FY | ★ |
| GST Tax Report rate-wise (0/5/12/18/28: taxable, CGST, SGST, IGST, total GST, invoice value) | `gst-rate-wise` | date, month | ★ |
| Quantity: product-wise, monthly, category-wise, total sold | `quantity-product`, `quantity-monthly`, `quantity-category`, `quantity-total` | date, category | Post |
| Current Stock | `stock-current` | category, low-stock only | ★ |
| Stock Register (movements) | `stock-register` | product, date | Post |
| Purchase Register | `purchase-register` | date, supplier | ★ |
| Purchase: supplier-wise, product-wise, monthly | `purchase-register-supplier`, `purchase-register-product`, `purchase-summary-monthly` | date | ★ |
| GST ITC register, GST output register (bill by bill) | `gst-itc-register`, `gst-output-register` | date, party | ★ |
| Stock categories register | `stock-category-register` | date, category | ★ |
| Customer Outstanding | `outstanding-customer` | as-on date, client | ★ |
| Supplier Outstanding | `outstanding-supplier` | as-on date, supplier | ★ |
| Profit & Loss Summary | `pl-summary` | FY, date | Post |

## Generic report screen
- Filter bar adapts to the filter list returned by `GET /reports` metadata.
- Phone: card list per row with key columns, tap to expand; tablet: horizontal scroll table
  with sticky first column. Totals row pinned.
- Drill-down: tap a row → voucher / party / product detail when a link id is present.
- Export button → choose PDF or Excel → download → open / share / print.
