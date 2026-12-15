# 03 — Dashboard

**Phase:** Launch · **Tasks:** APP-DSH-01…03 · **API:** `GET /companies/{c}/dashboard?fy=`

## KPIs (cards)
Today's Sales · Monthly Sales · Total Purchase (FY) · Total GST (output − input, and both) ·
Total Customers · Total Suppliers · Total Products · Low Stock Alerts (count, tap → list).
Also useful (from same API if available): Receivables, Payables, Cash + Bank balance.

## Charts (`fl_chart`)
- Monthly sales bar chart for the FY (Apr → Mar).
- Monthly GST summary (CGST/SGST/IGST stacked or output vs input).

## Behaviour
- Pull-to-refresh; skeleton while loading; tap a card → related report/list with filters set.
- Quick actions: New Sale, New Purchase, Receipt, Payment, Add Client, Add Product.
- Low-stock list: products where current stock ≤ minimum stock alert.
