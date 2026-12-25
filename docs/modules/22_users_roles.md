# 22 — Users and roles

**Tasks:** APP-USR-01…04 · **API:** `/users`, `/roles`, `/auth/me` · Web module 30 (T-201) · Asked by Akash 25 Dec 2026

- The owner opens Tools → Account → **Users** and **Roles**. Nobody else sees them.
- **Users:** name, email, role, optional mobile and password (empty: the server emails a link). Edit, turn off, send a password link, remove. The owner's row can't be changed.
- **Companies (APP-USR-04, web T-276):** the owner ticks one or more companies for each user; the user sees and opens only those. If a company is taken away while they work in it, the server answers 403 `COMPANY_NOT_ASSIGNED` and the app goes to the companies they still have.
- **Roles:** a name and, for each area sent by the server (`meta.areas`), the allowed actions. Any action brings View along.
- **What a role hides:** tabs show only the allowed screens, reports and quick actions; Edit, Delete, Cancel, Duplicate, + and "Add new" in pickers follow the role. A screen opened another way shows "Your role does not allow this screen".
- Only the owner: users, roles, new or deleted company, restore, unlock of a month or year, business name, delete account.
- The rules live in `lib/core/auth/access.dart` (`routeNeeds`, `reportNeeds`, `voucherArea`) and mirror the server's. The server decides; a 403 `ROLE_FORBIDDEN` reloads the user, so a changed role shows at once.
- A server that sends no `permissions` is treated as "everything allowed".
