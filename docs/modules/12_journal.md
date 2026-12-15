# 12 — Journal Voucher

**Phase:** Launch · **Tasks:** APP-JRN-01…03 · **API:** `/journals`

## Fields
Voucher No. (auto) · Date * · Rows: Ledger * · Dr amount or Cr amount · Narration.

## Behaviour
- Any number of Dr and Cr rows; running totals of Dr, Cr and Difference shown at the bottom.
- **Save disabled until Σ Dr = Σ Cr and > 0**; server also returns `UNBALANCED_VOUCHER`.
- Same ledger cannot be both Dr and Cr in one voucher (warn).
- Templates/hints for common entries: Adjustment, Depreciation, Outstanding expenses,
  Prepaid expenses, Provisions (pre-fills narration + suggested groups only; amounts by user).
- Edit/cancel like other vouchers; audit trail visible in detail.
