# 16 — Settings

**Phase:** Launch · **Tasks:** APP-SET-01…08 · **API:** `/companies/{c}/settings`, `/financial-years`

| Setting | Details |
|---|---|
| Financial Year | List FYs (Apr–Mar), select active, create next FY (server carries forward balances). Lock status shown. |
| Invoice / voucher numbering | Per voucher type: prefix, suffix, starting number, padding, reset per FY (default yes). Preview e.g. `INV/2026-27/0001`. |
| GST configuration | Company GST registration type (Regular / Unregistered for v1), default GST rate, rates from GST tax masters (`20_…`), round-off on/off, **allow negative stock** (default off). |
| Invoice customization | Choose invoice design — Classic / Modern / Compact (from `/invoice-templates`) with preview thumbnails; terms & conditions; bank details on invoice; signature/stamp image (if web supports); show/hide columns (discount, HSN). |
| Company logo | Shortcut to company form logo upload. |
| Backup & restore | Company backup or one year's backup as a file to save or share; restore checks the file, shows what is in it and always makes a **new company**, never overwrites (APP-SET-08). The server also takes daily backups. |
| Data Export Excel (APP-SET-09) | Menu → Tools & Utilities → Data Import Export: tick what to export and the dates of the entries; one Excel file, saved or shared (`GET /exports/excel`). |
| Excel / PDF export | Global default format for exports. |
| Account & security | Profile, change password, logout, delete account, (P1) app lock. |
| Appearance | Theme light/dark/system. |
| About | Version, terms, privacy policy, support contact. |

## Month lock (APP-SET-07)
Months of the working year up to today, each with its bill count and Lock. A bill in a locked month shows a lock, opens read-only and can still be printed, shared and duplicated. Unlock shows only when the server sends `can_unlock` (the business owner and Aristo admins, Akash 25 Dec). Admins also unlock from the subscriber page (APP-ADM-09).
