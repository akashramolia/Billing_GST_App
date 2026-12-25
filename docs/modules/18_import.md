# 18 — Import (Tally / Excel)

**Phase:** Launch — Excel import is needed before launch (Akash, 15 Dec); Tally XML is later ·
**Tasks:** APP-IMP-01…04 · **API:** `POST /companies/{c}/imports`, `GET /imports/{id}`

## Flow
1. Choose import type: Clients, Suppliers, Products, Ledgers (with opening balances), and
   later Tally masters/vouchers (XML export from Tally).
2. Download Excel template (server-provided URL) → fill → pick file (`file_picker`, XLSX/XML ≤ 5 MB).
3. Upload → server validates and processes (async) → app polls status → shows result:
   imported count, skipped rows with reasons; download error report.

Parsing happens on the server only (same logic as web).

## Import sales (XML) (APP-IMP-02, web T-217)
Sales list menu (⋮) and Settings → **Import sales (XML)**. Pick an `.xml` export of sales vouchers
(Tally's "Import Data" layout, UTF-16 or UTF-8) → upload with `type=sales_xml` → the server returns a
preview of every bill (number, date, client with "(new)", items, total in the file and here, status,
notes) and the lists of new clients and products → **Import N bills** commits the ready ones. Choice:
import the good bills and skip the rest, or import nothing if any bill has a problem. Bills keep
their own numbers; numbers already in the books show as "Already in your books" and are skipped.

## Import XML and Export XML: everything (APP-IMP-04, web T-272)
Tools → **Import XML**: the same screen with **Everything in the file** (default; `type=books_xml`, tick box
for opening balances → `openings`) or **Sales bills only** (`type=sales_xml`, preselected from the Sales list).
The preview shows counts and amount per kind with a total, new ledgers and items, and one line per entry with
its status. Changing what to import clears the check. Commit takes the choices of the upload.
Tools → **Export XML**: dates, kinds of entries, all masters, opening balances, separate voucher types →
`GET /exports/books-xml` → save or share. No kinds ticked = masters only. The rules are on the server
(web `docs/modules/20` and `21`). Both calls wait up to 4 minutes (`kLongRequest`).

## Import bank statement (APP-BNK-02, web T-231)
Bank Book → **Import bank statement**, shown only when the user object has `can_import_bank_statements`
(main admin and group admins inside a subscriber's books). Choose the bank account and the PDF → the
server opens it with its saved password patterns; only when none fits, the password is asked → entries
with a suggested ledger, tick boxes and "Check amount" marks → **Save N entries**. Entries without a
ledger go to Suspense A/c. Entries already in the books cannot be saved twice. The app never stores or
logs the password; patterns stay on the server and are not shown.

Many entries at once (APP-BNK-03): search (text, amount, date, ledger, voucher number; "suspense" finds
entries without a ledger) → **Select all found** → **Assign ledger to N selected**. It works on saved
entries too: the server changes the ledger in their voucher. **Don't save** / **Save these** set which
entries Save takes. The tick box means "selected"; a new search clears the selection.
