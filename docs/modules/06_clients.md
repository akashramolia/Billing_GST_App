# 06 — Client (Customer) Master

**Phase:** Launch · **Tasks:** APP-CLI-01…04 · **API:** `/companies/{c}/clients`

## Fields
Firm Name * · Address · State * (needed for Place of Supply) · State Code (auto) · GSTIN ·
PAN · Mobile · Email · Pincode · Opening Balance + Dr/Cr · Credit Limit · Credit Days.

## Screens
- Client list: search by name/GSTIN/mobile, shows outstanding balance.
- Client form (add/edit). **Fetch** in the GSTIN field
  (APP-CLI-05, also on supplier, ledger and company forms) fills name (if empty), address, city,
  pincode, state and PAN; hidden until the platform admin has added a lookup key on the web.
- Client detail tabs: Info · Sales history (`/clients/{id}/history`) · Outstanding
  (`/clients/{id}/outstanding`, bill-wise) · Ledger.
- Quick-add client from within the sales invoice form (bottom sheet).

## Rules
- GSTIN optional (B2C). If given: checksum valid, state code must match selected State,
  PAN auto-filled from GSTIN.
- Saving creates/updates the linked ledger under Sundry Debtors automatically (server).
- Delete only if no transactions (else 409; offer "mark inactive" if API supports it).
- Duplicate GSTIN within a company → server 422; show "Client with this GSTIN already exists".

## History (APP-HIS-01)
No History tab. The ⋮ menu has **Sales invoices** (this client's vouchers), **History** (who changed what, old → new, from `GET /clients/{id}/audit`) and Delete. Tabs: Info · Outstanding · Statement.
