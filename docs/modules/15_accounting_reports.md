# 15 — Accounting Reports

**Phase:** ★ launch set / Post-launch · **Tasks:** APP-ACR-01…10 · Uses the generic ReportScreen.

All support: date-wise filter, monthly summary, FY selection, ledger-wise and group-wise
filters where meaningful, PDF + Excel export.

| # | Report | Key | Phase |
|---|---|---|---|
| 1 | Day Book | `day-book` | ★ |
| 2 | Cash Book | `cash-book` | ★ |
| 3 | Bank Book | `bank-book` | ★ |
| 4 | Ledger Book | `ledger` | ★ |
| 5 | Group Summary | `group-summary` | Post |
| 6 | Trial Balance | `trial-balance` | ★ |
| 7 | Profit & Loss Account | `profit-loss` | ★ |
| 8 | Balance Sheet | `balance-sheet` | ★ |
| 9 | Receivable Outstanding | `outstanding-customer` | ★ (same data as customer outstanding) |
| 10 | Payable Outstanding | `outstanding-supplier` | ★ |
| 11 | Bill-wise Outstanding | `bill-wise` | Post |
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

## Standard and Amount-first T-formats (APP-RPT-10, labels renamed in APP-RPT-11; web T-142, T-213)
P&L, P&L summary and Balance Sheet show a two-sided statement from `meta.statement`. Chips pick **Standard** (default, style `tally`) or **Amount-first** (style `miracle`); labels never use another software's brand name (Akash 21 Dec); **Options** sets Detailed/Condensed, Horizontal (T)/Vertical, amounts in rupees/thousands/lakhs/crores, expand all levels (Standard), percentages, zero balances, gross profit (trading part) and transfer profit to capital (Amount-first). Tablets in horizontal layout show the sides next to each other; phones stack them. Standard prints group totals in the outer column and ledgers in the inner one; Amount-first prints the amount before the name and the group total under the amounts. Tapping a ledger opens its ledger report. PDF/Excel exports send the same options.

## Bank Book (APP-BNK-01, web T-231)
Also in Vouchers → Accounting. All bank accounts together, or one through the "Bank account" filter (cash is not offered). Cards show the other ledger, the bank account, reference and the bank's text.

## Ledger statement PDF layouts (APP-RPT-12, web T-281)
- Ledger report → Export: "PDF layout" chips **Company default (…)**, **Standard**, **Traditional**, **Memo style**. The pick is sent with the PDF export as `style=standard|tally|miracle`; Company default sends no `style`. Excel is unchanged.
- Settings → Invoice design → "Ledger statement PDF" sets the company default (`ledger_print_style` in `PUT /settings`).
- The server draws both layouts (Traditional: To/By lines, Carried Over / Brought Forward page totals; Memo style: credit and debit sides with Bill No under bills).
