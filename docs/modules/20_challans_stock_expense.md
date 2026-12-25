# 20 — Challans, proforma, stock, GST expense and fixed asset vouchers

**Tasks:** APP-NDC-01…04, APP-SMN-01, APP-GRT-01 · **Rules:** web repo `docs/modules/26-challans-stock-expense-vouchers.md`

| Document | Menu | Route | Behaviour |
|---|---|---|---|
| Delivery challan | Billing → Sales | `/vouchers/delivery_challan` | Moves stock until it is billed, no ledger postings |
| Proforma invoice | Billing → Sales | `/vouchers/proforma` | No stock, no postings |
| Purchase challan | Billing → Purchase | `/vouchers/purchase_challan` | Stock comes in until it is billed |
| Stock voucher | Billing → Stock | `/vouchers/stock_journal` | Lines in or out with a reason; only "in" lines send a rate |
| GST expenses voucher | Billing → GST expenses voucher | `/vouchers/gst_expense` | Lines name an expense ledger and an amount before GST; paid now or later; input tax credit on / off |
| Fixed asset GST voucher | same | `/vouchers/asset_purchase` | As above with a fixed asset ledger |

- **Billing a challan:** the sales / purchase form has "Add from challan or proforma" (open ones of the chosen
  party); a challan's page has "Make sales bill". The bill sends `source_voucher_ids` on create only.
- A billed document shows "Billed in …", has no Edit, Cancel or Delete, and lists filter with "Not billed yet".
- **Salesmen** (Masters): name and mobile, chosen on sales bills, challans and proformas.
- **GST tax masters** (Masters): rates offered in forms. A rate that is switched off stays on lines that already use it.
