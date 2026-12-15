# 18 — Import (Tally / Excel)

**Phase:** Post-launch (owner confirmed import is wanted; not required for 22 Dec) ·
**Tasks:** APP-IMP-01…03 · **API:** `POST /companies/{c}/imports`, `GET /imports/{id}`

## Flow
1. Choose import type: Clients, Suppliers, Products, Ledgers (with opening balances), and
   later Tally masters/vouchers (XML export from Tally).
2. Download Excel template (server-provided URL) → fill → pick file (`file_picker`, XLSX/XML ≤ 5 MB).
3. Upload → server validates and processes (async) → app polls status → shows result:
   imported count, skipped rows with reasons; download error report.

Parsing happens on the server only (same logic as web).
