# 08 — Products, Categories, Units & Stock

**Phase:** Launch · **Tasks:** APP-PRD-01…05 · **API:** `/companies/{c}/products`, `/categories`, `/units`

## Product fields
Product Name * · Category · Unit * (PCS, KG, GM, LTR, MTR, BOX, NOS… from `/units`) ·
Purchase Rate · Sales Rate · GST Rate * (the company's active rates from `/gst-rates`, 40 % included) · HSN/SAC Code ·
Type (Goods / Service — services have no stock) · Opening Stock (qty + value/rate) ·
Minimum Stock Alert · Rates inclusive of GST? (only if web repo supports; default exclusive).

## Screens
- Product list: search name/HSN, filter by category, chips for low stock; shows current stock.
- Product form with live preview "Sales rate ₹100 + 18% GST = ₹118".
- Product detail: info, current stock, stock movement history (`GET /products/{id}/stock-ledger`).
- Category management (simple list CRUD).

## Rules
- Stock changes only through vouchers (sales −, purchase +, credit/debit note when goods
  returned). No manual stock edit in v1 except opening stock (stock journal is later).
- Valuation FIFO (server). Current stock + value from API.
- Low stock = current stock ≤ minimum stock alert → dashboard alert.
- Product used in vouchers cannot be deleted (409); can be marked inactive if API supports.
- HSN: 4/6/8 digits (SAC for services starts with 99).

## History (APP-HIS-01)
⋮ → History (`GET /products/{id}/audit`), Stock register report, Delete.
