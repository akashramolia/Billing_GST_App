# 21 — GST returns, e-way bill and e-invoice

**Tasks:** APP-GSR-01, APP-EWB-01, APP-EIN-01 · **Rules:** web repo docs/modules `27-gst-returns.md`, `28-eway-bill-einvoice.md`

- **Returns** (Reports → GST utility): GSTR-1 (Monthly or IFF, one table at a time) and GSTR-3B by month, with the
  JSON file for the GST portal. GSTR-2A / 2B: upload the portal's file; bills are shown as matched, amount differs,
  not in books or not on portal. All use the generic report screen (`returnMonth`, `portalFile`, `upload` in
  `report_catalog.dart`).
- **E-way bill / e-invoice** (Billing): Generate lists the bills that need one and names what is missing in each;
  tick, make the portal file, upload it on the portal, then type back the number. Cancel records the cancellation
  made on the portal. Print works for active e-way bills. Registers are reports.
- **Login details** (Settings): saved for a later direct connection; the server never sends the password back.
- There is **no direct connection** to the government portals, and no file has been tried on a real portal yet.
