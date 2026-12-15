# 04 — Accounting Group Master

**Phase:** Launch · **Tasks:** APP-GRP-01…03 · **API:** `/companies/{c}/groups`

## Fields
Group Name * · Under Group (parent, dropdown; empty only for primary) · Group Nature
(Assets / Liabilities / Income / Expenses — inherited from parent for sub-groups) ·
Primary Group (Yes/No, read-only for seeded) · Notes.

## Default groups (seeded by server)
Capital Account, Loans (Liability), Current Liabilities, Fixed Assets, Current Assets,
Investments, Sales Accounts, Purchase Accounts, Direct Income, Indirect Income, Direct
Expenses, Indirect Expenses, Duties & Taxes, Sundry Debtors, Sundry Creditors, Bank Accounts,
Cash-in-Hand, Stock-in-Hand, Branch / Divisions.

## Screens
- Tree view (expand/collapse) with search; tap → group detail with child groups + ledgers.
- Create / edit form (create sub-group from a group's detail screen).
- Group-wise ledger report → opens `group-summary` report filtered by group.

## Rules
- Seeded/primary groups: cannot delete or rename (API flag `is_system`).
- Cannot delete a group that has sub-groups or ledgers (`can_delete=false`, 409 `GROUP_IN_USE`).
- Parent cannot be set to itself or a descendant (server validates; UI filters the dropdown).
