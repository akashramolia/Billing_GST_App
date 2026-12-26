# TESTING — Flutter App

## 1. Goals

1. **Money is always right.** Every GST / rounding / total path is unit tested.
2. **The API contract is respected.** DTO parsing is tested with real sample JSON.
3. **Critical flows work end-to-end** on Android and iOS before each release.

## 2. Test pyramid

| Level | Tool | What | Location |
|---|---|---|---|
| Unit | `flutter_test`, `mocktail` | GST preview calculator, validators, Decimal/format helpers, DTO ↔ entity mappers, controllers, ErrorMapper | `test/unit/...` mirroring `lib/` |
| Widget | `flutter_test` | Forms (validation, field errors from 422), lists (loading/empty/error/data), dashboard cards | `test/widget/...` |
| Contract | `http_mock_adapter` + JSON fixtures | Each repository against recorded API responses (`test/fixtures/api/*.json`) | `test/contract/...` |
| Integration / E2E | `integration_test` | Critical journeys against **staging API** | `integration_test/` |
| Manual | Checklist below | Real devices, PDF/print/share | Release checklist |

## 3. Coverage targets

- `core/gst`, `core/money`, `core/validators`: **100 % lines**.
- Controllers & repositories: ≥ 80 %.
- Overall: ≥ 70 % (reported, not a hard gate in v1).

## 4. GST test vectors (shared with backend)

`test/fixtures/gst_vectors.json` holds calculation cases (input lines + company/POS states →
expected taxable, CGST, SGST, IGST, round-off, grand total). The **same file** must exist in the
web repo tests so app preview and server results cannot drift. Minimum cases:

1. Intra-state, single line, 18 %, no discount.
2. Inter-state, single line, 18 % → IGST only.
3. Multiple lines with mixed rates 0/5/12/18/28.
4. Line discount % with fractional result (rounding to 2 dp per line).
5. Round-off up (x.50 → up) and down (x.49 → down).
6. Quantity with 3 decimals (e.g. 1.250 KG).
7. Zero-rated line (0 %) in a taxed invoice.
8. Odd paise CGST/SGST split (e.g. tax 0.05 → 0.03 + 0.02 or as server rule defines).
9. Large amounts (≥ ₹ 1 crore) — no overflow / precision loss.
10. Credit note partial return against an invoice.

## 5. Critical E2E journeys (must pass before every store release)

1. Register → login → create company (with logo) → select company.
2. Create client (GSTIN valid) + product → create intra-state sales invoice → PDF opens → share sheet appears.
3. Inter-state invoice shows IGST; totals equal server PDF.
4. Purchase entry increases stock; sales reduces stock; Current Stock report matches.
5. Receipt against invoice → Customer Outstanding reduces.
6. Journal: unbalanced cannot save; balanced saves → Trial Balance balanced.
7. Cancel invoice → appears as cancelled, stock and ledgers reversed.
8. Switch company → no data from old company visible.
9. Each report loads with filters and exports PDF + XLSX.
10. Logout → token revoked; back button cannot reveal data.

## 6. Manual release checklist

- [ ] Android phone (small screen), Android tablet, iPhone, iPad.
- [ ] Dark mode, font scale 130 %.
- [ ] Slow network (3G profile) and no network: friendly errors + retry.
- [ ] Print via system print dialog (Android & iOS).
- [ ] WhatsApp share with PDF attachment.
- [ ] Rupee formatting with lakhs/crores.
- [ ] App icon, splash, app name "Aristo: Billing & GST".

## 7. Commands

```
flutter analyze
dart format --set-exit-if-changed .
flutter test --coverage
flutter test integration_test --dart-define=FLAVOR=staging   # needs a test account
```

## 8. CI (GitHub Actions — task APP-INF-04)

On every PR: format check, analyze, unit + widget + contract tests, coverage report.
APKs are built from `main` once a night when something was merged, on `v*` tags and on demand (`build-apk.yml` > Run workflow, any branch), not on PRs:
the repository is private, so Actions minutes and file storage are limited. APKs are kept 5 days.
Integration tests run manually before release (they need staging credentials stored as
GitHub secrets, never in the repo).

## 9. Test data rules

- Use a dedicated staging subscriber account; never test against real customer data in prod.
- Fixtures contain fake GSTINs that pass checksum (e.g. generated), fake names, `example.com` emails.
