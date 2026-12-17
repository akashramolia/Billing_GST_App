# STANDARDS — Coding & UI Standards (Flutter App)

## 1. Toolchain

| Item | Standard |
|---|---|
| Flutter | Latest **stable** channel at project start; version pinned in `.fvmrc` / README |
| Dart | 3.x, sound null safety |
| Min Android | API 23 (Android 6.0), target latest required by Play Store |
| Min iOS | iOS 13 |
| Lints | `flutter_lints` + `very_good_analysis` style rules (`analysis_options.yaml`) |
| Formatting | `dart format` (page width 120, set in `analysis_options.yaml`) — CI fails on unformatted code |

## 2. Core packages (approved list)

Add a new package only after noting it in the task Notes and checking it is maintained
(pub.dev score, recent release, null-safe).

| Purpose | Package |
|---|---|
| State management / DI | `flutter_riverpod`, `riverpod_annotation` (+ `riverpod_generator`) |
| Routing | `go_router` |
| HTTP | `dio` (+ interceptors for auth, company header, logging in debug) |
| Models / JSON | `freezed`, `json_serializable` |
| Money / quantities | `decimal` |
| Secure storage | `flutter_secure_storage` (token only) |
| Simple prefs | `shared_preferences` (non-sensitive UI prefs only) |
| Dates / numbers | `intl` (locale `en_IN`) |
| Charts | `fl_chart` |
| PDF view / print | `printing` (print & preview server PDFs) , `pdfx` or `printing` raster for preview |
| Share (WhatsApp etc.) | `share_plus` |
| Files | `path_provider`, `file_picker` (logo, Excel import), `open_filex` |
| Images | `image_picker`, `cached_network_image` |
| Forms | Flutter `Form` + custom validators in `core/validators` |
| Testing | `flutter_test`, `mocktail`, `integration_test`, `http_mock_adapter` |

Later phase only: `drift` (SQLite offline), `mobile_scanner` (barcode), thermal printer plugin.

## 3. Folder structure

```
lib/
  main.dart                 # entry; reads flavor via --dart-define
  app/                      # MaterialApp, router, theme, l10n setup
  core/
    config/                 # env, flavor, API base URL
    network/                # Dio client, interceptors, ApiException, result types
    auth/                   # token storage, session state
    context/                # active company + financial year providers
    money/                  # Decimal helpers, INR formatting, rounding
    gst/                    # preview calculator (mirror of server rules)
    validators/             # GSTIN, PAN, mobile, pincode, IFSC, email
    widgets/                # shared widgets (AppScaffold, MoneyField, DateRangePicker...)
    utils/
  features/
    <module>/
      data/                 # DTOs, API data source, repository impl
      domain/               # entities, repository interface, use-cases (when non-trivial)
      presentation/         # screens, widgets, controllers (Riverpod Notifiers)
l10n/                       # ARB files
test/                       # mirrors lib/
integration_test/
```

## 4. Naming

- Files: `snake_case.dart`. Classes: `PascalCase`. Variables/functions: `camelCase`.
- Screens end with `Screen` (`SalesInvoiceFormScreen`), controllers with `Controller`,
  repositories `XxxRepository` (interface) / `XxxRepositoryImpl`, DTOs `XxxDto`.
- Providers end with `Provider` (`salesInvoiceListProvider`).
- Route names in `app/router/routes.dart` as constants; paths kebab-case (`/sales-invoices/:id`).
- Task IDs: `APP-<MODULE>-<NN>` (see `TASKS.md`).

## 5. Code style

- Widgets are small and stateless where possible; extract when a build method > ~80 lines.
- No logic in `build()` beyond formatting. Calculations live in `core/gst` / controllers.
- Use `freezed` sealed classes for UI state: `loading | data | error`.
- Handle every `AsyncValue` state (loading, error with retry, empty state, data).
- `const` constructors wherever possible.
- No `print`. Use a `Logger` wrapper that is silent in release builds and never logs tokens,
  passwords or full request bodies.
- No `!` (null assertion) on data from the API; parse defensively in DTOs.
- Public classes/methods in `core/` have dartdoc comments.

## 6. Money, numbers & dates

- All money/qty/rates are `Decimal`. JSON money comes as **strings** (`"1234.50"`); parse with
  `Decimal.parse`. Never convert to `double` except for chart rendering.
- Display money with Indian grouping: `₹ 1,23,456.78` (`NumberFormat.currency(locale: 'en_IN')`).
- Quantities: up to 3 decimals; strip trailing zeros on display.
- Dates sent to API as `YYYY-MM-DD`; displayed as `dd-MM-yyyy`. Timestamps are UTC from the
  API and shown in device local time (IST for most users).

## 7. UI / UX standards

- Material 3, single theme file, light + dark. Brand name: **Aristo: Billing & GST**.
- Layout: responsive — phone (bottom nav / drawer) and tablet (navigation rail + master-detail).
- Main navigation mirrors the client's menu: **Dashboard · Masters · Vouchers · Reports · Settings**.
- Forms: labelled fields, inline validation, required marker `*`, numeric keyboards for numbers,
  `textCapitalization` for names, GSTIN/PAN uppercase.
- Long lists: paginated (infinite scroll), search box with 400 ms debounce, pull-to-refresh.
- Destructive actions (cancel invoice, delete master) need a confirmation dialog stating the effect.
- Loading: skeletons for lists, progress on buttons; never freeze the UI.
- Errors: friendly message + "Retry"; validation errors from 422 mapped onto form fields.
- Accessibility: min touch target 48 dp, semantic labels, supports system font scaling to 130%.
- Show the active **company name + FY** in the app bar of every business screen.

- **Look (Akash 18 Dec, APP-UI-01):** every screen uses the Reports-menu style from `lib/core/widgets/ui.dart`: "● Section" titles, white outlined cards (radius 12–14, thin border), colour only on icons (`IconBadge` light tint), dots, thin borders, pills and text. **Never fill a whole card or tile with colour.**

## 8. Git standards

- Branches: `feature/<task-id>-short-name`, `fix/<task-id>-short-name`, `docs/...`.
- Commits: Conventional Commits — `feat(sales): add invoice form (APP-SAL-02)`.
- PR description: what, why, task IDs, screenshots for UI, test evidence.
- `main` is always releasable.

## 9. Definition of Done

A task is **Done** only when:
1. Code meets this file and `RULES.md`; `flutter analyze` clean, `dart format` applied.
2. Unit/widget tests written per `TESTING.md`; all tests pass.
3. Works against the real API on the dev/staging server for Android and iOS.
4. Module doc updated; `TASKS.md` status/progress/notes updated.
5. Reviewed and approved by Akash.
