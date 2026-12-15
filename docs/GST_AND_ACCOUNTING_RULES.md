# GST & Accounting Rules (calculation reference)

The **server is authoritative**. This file documents the algorithm the app's
`GstPreviewCalculator` mirrors. It must match the web repo's rules doc; if they differ, the web
repo wins and this file is updated. Status: **proposed — confirm with web repo before coding.**

## 1. Tax type decision

```
companyStateCode = active company's state code (first 2 digits of its GSTIN, or State master)
posStateCode     = Place of Supply state code (defaults to client's state; editable)
if posStateCode == companyStateCode  → INTRA  → CGST + SGST (each rate/2)
else                                  → INTER  → IGST (full rate)
```
Purchases: compare supplier's state with company state the same way.
Reverse charge = Yes: tax is computed and shown but not added to the amount payable to the
supplier/collected from customer (server posts to RCM ledgers). UI shows a note.

## 2. Line calculation (per line, all `Decimal`, round half-up to 2 dp)

```
gross        = qty × rate
discountAmt  = round2(gross × discount% / 100)
taxable      = round2(gross − discountAmt)
if INTRA:
  cgst = round2(taxable × (gstRate/2) / 100)
  sgst = round2(taxable × (gstRate/2) / 100)   # same as cgst, no odd-paise split
  igst = 0
else:
  igst = round2(taxable × gstRate / 100)
lineTotal = taxable + cgst + sgst + igst
```
qty: up to 3 dp. rate: up to 2 dp (4 dp if the web repo allows). discount%: up to 2 dp.

## 3. Invoice totals

```
totalTaxable = Σ taxable
totalCgst/Sgst/Igst = Σ per line
beforeRound  = totalTaxable + totalCgst + totalSgst + totalIgst
grandTotal   = round to nearest rupee, half-up (x.50 → up)
roundOff     = grandTotal − beforeRound   (range −0.50 … +0.50, can be disabled in settings)
```
Amount in words (Indian system: lakh, crore) is printed on PDF by the server.

## 4. Rate-wise GST summary (reports & PDF)

Group lines by gstRate (0/5/12/18/28) → Σ taxable, CGST, SGST, IGST, total GST, invoice value.

## 5. Accounting postings (done by the server; shown read-only in app)

| Voucher | Debit | Credit |
|---|---|---|
| Sales | Customer (Sundry Debtors) — grand total | Sales A/c (taxable), Output CGST, Output SGST / Output IGST, Round Off (±) |
| Purchase | Purchase A/c (taxable), Input CGST, Input SGST / Input IGST, Round Off (±) | Supplier (Sundry Creditors) |
| Payment | Paid-to ledger (supplier/expense/other) | Cash / Bank |
| Receipt | Cash / Bank | Received-from ledger (customer/other) |
| Journal | Any ledgers | Any ledgers (Σ Dr = Σ Cr) |
| Credit Note | Sales Return A/c, Output CGST, Output SGST / IGST | Customer |
| Debit Note | Supplier | Purchase Return A/c, Input CGST, Input SGST / IGST |

Cancel = voucher marked *Cancelled*; its postings and stock movements stop counting in all
reports, number is never reused, audit trail kept (Tally style, confirmed by Akash 15 Dec).
Edit = server reverses old postings and posts new ones in one transaction (audit trail kept).

## 6. Default accounting groups (seeded per company by server)

Capital Account, Loans (Liability), Current Liabilities, Fixed Assets, Current Assets,
Investments, Sales Accounts, Purchase Accounts, Direct Income, Indirect Income, Direct Expenses,
Indirect Expenses, Duties & Taxes, Sundry Debtors, Sundry Creditors, Bank Accounts,
Cash-in-Hand, Stock-in-Hand, Branch / Divisions. Nature: Assets / Liabilities / Income / Expenses.
Default ledgers (server): Cash, Sales, Purchase, Sales Return, Purchase Return, Output/Input
CGST/SGST/IGST, Round Off. Primary groups cannot be deleted.

## 7. Stock

- Sales & Debit Note (if goods returned) reduce stock; Purchase & Credit Note (if goods returned) increase.
- Valuation FIFO (server). Negative stock: company setting `allow_negative_stock`,
  **default off** → server rejects a sale/debit note beyond available stock; the app blocks
  it up front. When the setting is on, the app only warns.

## 8. Validation formats

| Field | Rule |
|---|---|
| GSTIN | 15 chars: 2-digit state code + 10-char PAN + entity digit + `Z` + checksum char (mod-36 checksum); uppercase |
| PAN | `[A-Z]{5}[0-9]{4}[A-Z]` |
| Mobile | 10 digits starting 6–9 |
| Pincode | 6 digits, not starting with 0 |
| IFSC | `[A-Z]{4}0[A-Z0-9]{6}` |
| HSN/SAC | 4, 6 or 8 digits |
| State code | 2 digits from the official GST state code list (incl. 97 Other Territory) |
