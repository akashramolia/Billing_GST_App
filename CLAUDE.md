# CLAUDE.md — Aristo: Billing & GST (Flutter App)

Flutter (Android + iOS) client for a SaaS GST billing + double-entry accounting product.
Backend is a separate Laravel API repo (`akashramolia/billing_gst_web_api`).

## Before doing anything
1. Work only on tasks in `TASKS.md`, in `PLAN.md` order. Ask Akash before adding scope.
2. Read, in order: `RULES.md` → `AI_KNOWLEDGE.md` → the relevant `docs/modules/*.md` →
   `TASKS.md` (find the task ID you are working on).
3. For data work read `docs/API_CONTRACT.md` and confirm the endpoint exists in the web repo docs.
4. For any money/tax/voucher work read `docs/GST_AND_ACCOUNTING_RULES.md`.

## Current state
- Development started 15 Dec 2026 (approved by Akash). Phase order in `PLAN.md`.
- Track by task and order, not dates. P0 tasks in `TASKS.md` come first.

## Stack
Flutter stable · Dart 3 · Riverpod · go_router · Dio · freezed/json_serializable · decimal ·
flutter_secure_storage · intl (en_IN) · fl_chart · printing · share_plus.

## Commands (once the project exists)
```
flutter pub get
dart run build_runner build --delete-conflicting-outputs
flutter analyze
dart format --set-exit-if-changed .
flutter test
flutter run --dart-define=FLAVOR=dev
```

## Golden rules (full list in RULES.md)
- Server is authoritative for GST, numbering, postings, stock and reports.
- Money/qty/rates are `Decimal`. Never `double`.
- Posted vouchers: cancel, never delete. Creates send `client_uuid`.
- Feature-first: `lib/features/<module>/{data,domain,presentation}`; no HTTP in widgets.
- Never mention plans, prices, upgrades or purchases anywhere in the app (Akash, 25 Dec 2026); it must look as if there were none.
- Token only in secure storage; no secrets or PII in logs or git.
- Update `TASKS.md` (status, progress, notes) and the module doc in the same PR as the code.
- Branch + PR for every change; never push to `main`.
