# 10 — Purchase Entry (Purchase Voucher)

**Phase:** Launch · **Tasks:** APP-PUR-01…06 · **API:** `/companies/{c}/purchases`

## Fields
Voucher No. (auto) · Supplier Bill / Invoice No. * · Bill Date * · Supplier (ledger) * ·
Supplier GSTIN (auto, read-only) · Purchase Ledger (default "Purchase") · Reverse Charge ·
Lines: Product * · HSN · Qty * · Unit · Rate * (default purchase rate) · Discount % ·
Taxable · GST % · Input CGST · Input SGST · Input IGST · Total · Round Off · Grand Total ·
Narration.

## Behaviour
- Intra/inter decided by supplier state vs company state.
- Saving posts: Purchase A/c Dr, Input GST Dr → Supplier Cr (server) and **increases stock**.
- Duplicate supplier bill no. for the same supplier in the same FY → server warning/422.
- Screens: list (filters: date, supplier), form, detail, cancel, attach PDF view (server PDF
  of the purchase voucher, if provided).
- Supplier-wise history lives on the supplier detail screen; Purchase Register in reports.
