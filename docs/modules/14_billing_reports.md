# 14 — Billing, GST & Stock Reports

**Phase:** Launch (★ = launch set) / Post-launch · **Tasks:** APP-RPT-01…12 ·
**API:** `GET /companies/{c}/reports/{key}`

All reports use one generic **ReportScreen** (filters → table/summary → export). Every report
supports date range, month, FY filters and **PDF + Excel export** (server-generated).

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
| Customer Outstanding | `outstanding-customer` | as-on date, client | ★ |
| Supplier Outstanding | `outstanding-supplier` | as-on date, supplier | ★ |
| Profit & Loss Summary | `pl-summary` | FY, date | Post |

## Generic report screen
- Filter bar adapts to the filter list returned by `GET /reports` metadata.
- Phone: card list per row with key columns, tap to expand; tablet: horizontal scroll table
  with sticky first column. Totals row pinned.
- Drill-down: tap a row → voucher / party / product detail when a link id is present.
- Export button → choose PDF or Excel → download → open / share / print.
