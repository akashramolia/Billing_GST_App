# Module Index

One file per module. Each file lists: purpose, screens, fields, behaviour rules, API used,
validation, edge cases, phase (v1 launch / post-launch) and task IDs in `TASKS.md`.

| # | File | Module | Phase |
|---|---|---|---|
| 01 | [01_auth_account.md](01_auth_account.md) | Login, register, password, profile, plan, account deletion | Launch |
| 02 | [02_company.md](02_company.md) | Company master, multi-company, company & FY switcher | Launch |
| 03 | [03_dashboard.md](03_dashboard.md) | Dashboard KPIs & charts | Launch |
| 04 | [04_accounting_groups.md](04_accounting_groups.md) | Accounting group master | Launch |
| 05 | [05_ledgers.md](05_ledgers.md) | Ledger master | Launch |
| 06 | [06_clients.md](06_clients.md) | Client (customer) master | Launch |
| 07 | [07_suppliers.md](07_suppliers.md) | Supplier master | Launch |
| 08 | [08_products_stock.md](08_products_stock.md) | Products, categories, units, stock | Launch |
| 09 | [09_sales_invoice.md](09_sales_invoice.md) | Sales invoice / sales voucher | Launch |
| 10 | [10_purchase.md](10_purchase.md) | Purchase entry / purchase voucher | Launch |
| 11 | [11_receipt_payment.md](11_receipt_payment.md) | Receipt & payment vouchers | Launch |
| 12 | [12_journal.md](12_journal.md) | Journal voucher | Launch |
| 13 | [13_credit_debit_notes.md](13_credit_debit_notes.md) | Credit & debit notes | Launch (basic) |
| 14 | [14_billing_reports.md](14_billing_reports.md) | Sales/purchase/GST/quantity/stock reports | Launch (core set) |
| 15 | [15_accounting_reports.md](15_accounting_reports.md) | Day book … balance sheet, cash flow | Launch (core set) |
| 16 | [16_settings.md](16_settings.md) | FY, numbering, GST config, invoice format, profile | Launch |
| 17 | [17_pdf_print_share.md](17_pdf_print_share.md) | PDF view, print, WhatsApp share, exports | Launch |
| 18 | [18_import.md](18_import.md) | Tally / Excel import | Launch (Excel) / Later (Tally) |
| 19 | [19_future_roadmap.md](19_future_roadmap.md) | Offline sync, printer, barcode | Later |
| 20 | [20_challans_stock_expense.md](20_challans_stock_expense.md) | Challans, proforma, stock, GST expense, fixed asset, salesmen | Post-launch |
| 21 | [21_gst_portal.md](21_gst_portal.md) | GST returns, e-way bill, e-invoice | Post-launch |
| 22 | [22_users_roles.md](22_users_roles.md) | Users with roles and permissions | Post-launch |

Common to every business module:
- Works inside the **active company + financial year** (shown in app bar).
- Lists: paginated, searchable, pull-to-refresh, empty state, error + retry.
- Forms: client-side validation + server 422 field errors; unsaved-changes warning on back.
- Creates send `client_uuid` (idempotency). Posted vouchers are cancelled, never deleted.
