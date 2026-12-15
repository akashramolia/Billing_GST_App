# 05 — Ledger Master

**Phase:** Launch · **Tasks:** APP-LED-01…04 · **API:** `/companies/{c}/ledgers`

## Fields
Ledger Name * · Under Group * · Opening Balance · Balance Type (Dr/Cr) · GST Applicable ·
GSTIN · PAN · Address · State · State Code (auto) · Mobile · Email · Credit Limit ·
Credit Days · Bank Name / Account No. / Branch · IFSC.
Fields shown depend on the group (party fields for Debtors/Creditors, bank fields for Bank
Accounts, minimal fields for expenses/income).

## Screens
- Ledger list grouped/filterable by group; search; balance shown per ledger.
- Ledger form.
- Ledger detail: info + **transaction history** (`GET /ledgers/{id}/transactions`) with date
  filter, running balance, tap → open voucher. Export → `ledger-book` report.

## Rules
- Customer ledgers are created automatically from Client Master (Sundry Debtors) and supplier
  ledgers from Supplier Master (Sundry Creditors). Clients/suppliers are views over ledgers
  (same id).
- Ledgers used in any transaction cannot be deleted (`can_delete=false`, 409 `LEDGER_IN_USE`).
- System ledgers (Cash, Sales, Purchase, GST ledgers, Round Off) cannot be deleted/renamed.
- Opening balance applies to the first FY; later FYs carry forward (server).
