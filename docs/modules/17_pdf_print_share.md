# 17 — PDF, Print, Share & Export

**Phase:** Launch · **Tasks:** APP-PDF-01…04

## Principles
- PDFs and XLSX files are generated **by the server** (same output as the web panel).
- The app downloads to the temp directory via `FileService` and then:
  - **View:** in-app PDF viewer (`printing` package preview).
  - **Print:** system print dialog (`Printing.layoutPdf`) — Wi-Fi / cloud printers.
  - **Share:** `share_plus` share sheet with the PDF attached; WhatsApp appears there.
    Pre-filled text: "Invoice INV/2026-27/0001 for ₹1,180.00 from <Company>".
  - **WhatsApp direct to client number** (optional): if client mobile exists, offer
    "Send link on WhatsApp" using `share-link` URL + `https://wa.me/91XXXXXXXXXX?text=` .
- File names: `<DocType>_<Number>_<Party>.pdf` with unsafe characters replaced.
- Large exports: show progress; receive timeout 60 s; allow cancel.

## Invoice formats
Three designs at launch (Akash, 15 Dec): **Classic, Modern, Compact** (`?format=classic|modern|compact`,
plus `copy=original|duplicate|triplicate`). Selectable per company (settings) and overridable per print (`?format=`). Formats come from
the server list; the app never renders invoice layouts itself.

## Later
Thermal / Bluetooth printers (58/80 mm) — see roadmap.
