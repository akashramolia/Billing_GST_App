# 02 — Company Master & Context

**Phase:** Launch · **Tasks:** APP-COM-01…06

## Purpose
A subscriber manages multiple companies. All business data belongs to one company and one
financial year. The user selects the active company at login and can switch from the app bar.

## Fields
| Field | Type | Rules |
|---|---|---|
| Company Name * | text | ≤ 150 chars |
| Address * | multiline | |
| State * | dropdown (all Indian states/UTs from `/states`) | |
| State Code | auto from State, read-only | 2 digits |
| GSTIN | text, uppercase | optional (unregistered business allowed); if given: checksum valid and first 2 digits = state code |
| PAN | text, uppercase | format; if GSTIN given, must equal GSTIN chars 3–12 (auto-fill) |
| Mobile | 10 digits | |
| Email | email | |
| Pincode | 6 digits | |
| Logo | image PNG/JPG ≤ 1 MB, cropped square/landscape | `POST /companies/{c}/logo` |
| Financial year start | date (default 1 April of current FY) | creates first FY |

## Screens
- Company list (cards with logo, name, GSTIN) — add, edit, view, delete.
- Company form (create/edit).
- Select company (after login when > 1 company; auto-select if exactly 1; create wizard if 0).
- Company + FY switcher (bottom sheet from the app bar).

## Rules
- On create, server seeds default groups, default ledgers, numbering series and FY.
- Delete company: only if API allows (`can_delete`); strong confirmation (type company name).
- Switching company/FY invalidates all company-scoped providers and returns to Dashboard.
- Last active company id + FY persisted in prefs (ids only) and restored at startup if still valid.
- The server may refuse another company (`NOT_AVAILABLE`); the New button is left out when `create_company` is in `unavailable`.
