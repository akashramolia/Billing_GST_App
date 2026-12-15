# 13 — Credit Note & Debit Note

**Phase:** Launch (basic) · **Tasks:** APP-CDN-01…05 · **API:** `/credit-notes`, `/debit-notes`

## Credit Note (sales return / reduction to customer)
Voucher No. (auto) · Credit Note No. · Date * · Customer * · Original Invoice (picker from
customer's invoices) · Original Invoice Date (auto) · Reason (Sales return / Rate difference /
Discount / Other) · Type: **GST credit note** (with items + tax) or **Financial credit note**
(amount only, no GST, no stock) · Lines: Product · Qty (≤ invoiced − already returned) · Rate ·
Taxable · GST % · CGST · SGST/IGST · Total.
Postings: Sales Return Dr, Output GST Dr → Customer Cr. Stock increases when goods returned.

## Debit Note (purchase return / claim on supplier)
Mirror of credit note against a purchase bill: Supplier Dr → Purchase Return Cr, Input GST Cr.
Stock decreases when goods returned.

## Rules
- Tax type follows the original invoice (intra/inter).
- Appears in Credit/Debit Note Registers and GST reports.
- PDF + share like invoices.
