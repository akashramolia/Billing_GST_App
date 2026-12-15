# 11 — Receipt & Payment Vouchers

**Phase:** Launch · **Tasks:** APP-RCP-01…05, APP-PAY-01…05 · **API:** `/receipts`, `/payments`

## Receipt fields
Voucher No. (auto) · Date * · Received From (ledger) * · Cash/Bank Ledger * · Amount * ·
Payment Mode (Cash / Bank / UPI / Cheque) · UTR / Transaction No. · Cheque No. & Date ·
Bill-wise adjustment · Narration.

## Payment fields
Voucher No. (auto) · Date * · Paid To (ledger: supplier/expense/other) * · Cash/Bank Ledger * ·
Amount * · Payment Mode · Reference No. · Cheque No. · Bill-wise adjustment · Narration.

## Bill-wise adjustment
- On selecting a party, load open bills (`GET /ledgers/{id}/outstanding-bills`).
- User allocates amounts against bills (auto-allocate oldest first button); remainder becomes
  **Advance** (on account).
- Σ allocations ≤ amount; validation shown live.

## Multiple entries
"Multiple ledger" mode: several party/expense rows in one voucher, each with amount; total
equals cash/bank side (posting stays balanced).

## Postings (server)
Receipt: Cash/Bank Dr → Party Cr. Payment: Party/Expense Dr → Cash/Bank Cr.

## Actions
View, edit, cancel, PDF (payment/receipt slip), share.
