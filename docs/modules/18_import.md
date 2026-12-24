# 18 — Import (Tally / Excel)

**Phase:** Launch — Excel import is needed before launch (Akash, 15 Dec); Tally XML is later ·
**Tasks:** APP-IMP-01…03 · **API:** `POST /companies/{c}/imports`, `GET /imports/{id}`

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
