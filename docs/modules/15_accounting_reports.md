# 15 — Accounting Reports

**Phase:** ★ launch set / Post-launch · **Tasks:** APP-ACR-01…10 · Uses the generic ReportScreen.

All support: date-wise filter, monthly summary, FY selection, ledger-wise and group-wise
filters where meaningful, PDF + Excel export.

| # | Report | Key | Phase |
|---|---|---|---|
| 1 | Day Book | `day-book` | ★ |
| 2 | Cash Book | `cash-book` | ★ |
| 3 | Bank Book | `bank-book` | ★ |
| 4 | Ledger Book | `ledger-book` | ★ |
| 5 | Group Summary | `group-summary` | Post |
| 6 | Trial Balance | `trial-balance` | ★ |
| 7 | Profit & Loss Account | `profit-loss` | ★ |
| 8 | Balance Sheet | `balance-sheet` | ★ |
| 9 | Receivable Outstanding | `receivable-outstanding` | ★ (same data as customer outstanding) |
| 10 | Payable Outstanding | `payable-outstanding` | ★ |
| 11 | Bill-wise Outstanding | `bill-wise-outstanding` | Post |
| 12 | Voucher Register | `voucher-register` | Post |
| 13 | Journal Register | `journal-register` | Post |
| 14 | Payment Register | `payment-register` | Post |
| 15 | Receipt Register | `receipt-register` | Post |
| 16 | Credit Note Register | `credit-note-register` | Post |
| 17 | Debit Note Register | `debit-note-register` | Post |
| 18 | GST Input Tax Report | `gst-input` | ★ |
| 19 | GST Output Tax Report | `gst-output` | ★ |
| 20 | Cash Flow Statement | `cash-flow` | Post |

## Special layouts
- Trial Balance / Balance Sheet / P&L: two-column (Dr/Cr or Liabilities/Assets) on tablet,
  stacked sections on phone, expandable groups → ledgers → ledger book drill-down.
- Trial Balance shows a red banner if Dr ≠ Cr (should never happen; indicates server bug).
- Post-launch registers reuse the voucher-register layout with a type filter, so they are cheap
  to add once the generic screen exists.
