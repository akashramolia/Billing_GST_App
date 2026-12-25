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

A purchase can also hold charges typed by hand: **Add charge** under the items, with a charges ledger, the amount before
GST and the GST % (web T-273).

## Purchase bill from PDF (APP-PUR-07, Akash 25 Dec; web T-247)
Vouchers → Purchase → **Purchase bill from PDF**, or the PDF button on the purchase list. Choose the supplier's
PDF, check the supplier, bill no., dates and lines (tap a line to change it), save. The server reads the PDF and does
all sums and checks again after every change; problems stop the save, warnings do not. New suppliers and products are
marked and added on save. Loading, freight, packing and the like are marked **CHARGE** and go to an expense ledger, not to
a product (web T-273); in the line editor choose Product or Charge, and the ledger. A bill already in the books shows **Open the saved bill**. Scans and photos cannot be read.
