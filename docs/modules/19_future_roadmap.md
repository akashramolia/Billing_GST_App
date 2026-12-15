# 19 — Future Roadmap (not in v1)

| Feature | Notes for design today |
|---|---|
| Offline mode (SQLite + sync) | `drift` local DB, repository interfaces already abstract data source; outbox + draft numbers; server assigns final numbers |
| Thermal / Bluetooth printer | 58/80 mm ESC/POS; needs compact invoice format from server (text/raster) |
| Barcode scanning | `mobile_scanner`; product barcode field needed in Product master + API |
| e-Invoice (IRN / QR) & e-Way Bill | Server-side GSP integration; app shows IRN, QR, status |
| GSTR-1 (B2B, B2C, HSN summary) & JSON export | Server report; app uses generic ReportScreen |
| Multi-user access (Admin / Accountant / Billing operator) | Add role + permission checks driven by `/auth/me.permissions`; hide actions accordingly |
| Paid plans / trial / in-app payments | Plan limits already read from API; payments via web or store billing (decision later) |
| Composition scheme, TCS/TDS, cess, batch/expiry | Data model changes on server first |
| Push notifications, crash reporting | Needs owner approval (privacy) |
| Stock journal / manual stock adjustment | Server voucher type |
| Contra voucher (cash ↔ bank) | Not in client list; add if requested |
