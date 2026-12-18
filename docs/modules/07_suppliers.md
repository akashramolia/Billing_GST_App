# 07 — Supplier Master

**Phase:** Launch · **Tasks:** APP-SUP-01…04 · **API:** `/companies/{c}/suppliers`

Same structure as Client Master (`06_clients.md`) with these differences:
- Linked ledger under **Sundry Creditors**.
- Detail tabs: Info · Purchase history (`/suppliers/{id}/history`) · Outstanding (payable,
  bill-wise) · Ledger.
- Quick-add supplier from the purchase form.

Fields: Firm Name * · Address · State * · State Code (auto) · GSTIN · PAN · Mobile · Email ·
Pincode · Opening Balance + Dr/Cr · Credit Days.

## History (APP-HIS-01)
Same as clients: ⋮ → Purchases, History (`GET /suppliers/{id}/audit`), Delete.
