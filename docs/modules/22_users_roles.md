# 22 — Users and roles

**Tasks:** APP-USR-01…05 · **API:** `/users`, `/roles`, `/auth/me` · Web module 30 (T-201) · Asked by Akash 25 Dec 2026

- The owner opens Tools → Account → **Users** and **Roles**. Nobody else sees them.
- **Users:** name, email, role, companies and mobile number (required). No password: the server emails a login ID and password to a new person, or "you were added" to somebody who already uses Aristo. Edit, turn off, send a password link, remove. The owner's row can't be changed.
- **Companies (APP-USR-04, web T-276):** the owner ticks one or more companies for each user; the user sees and opens only those. If a company is taken away while they work in it, the server answers 404 `COMPANY_NOT_FOUND` and the app goes to the companies they still have.
- **Several businesses (APP-USR-05, web T-279):** one login can work for several subscribers and own a business too. After login a list of the companies shows, grouped by business; switch any time from the company name on top. Role and rights belong to the open company (`Company.access`, `accessProvider`). Creating a company, the business name and deleting the account go by the user's own account (`mayCreateCompanyProvider`, `AppUser.hasOwnAccount`).
- **Roles:** a name and, for each area sent by the server (`meta.areas`), the allowed actions. Any action brings View along.
- **What a role hides:** tabs show only the allowed screens, reports and quick actions; Edit, Delete, Cancel, Duplicate, + and "Add new" in pickers follow the role. A screen opened another way shows "Your role does not allow this screen".
- Only the owner: users, roles, new or deleted company, restore, unlock of a month or year, business name, delete account.
- The rules live in `lib/core/auth/access.dart` (`routeNeeds`, `reportNeeds`, `voucherArea`) and mirror the server's. The server decides; a 403 `ROLE_FORBIDDEN` reloads the user, so a changed role shows at once.
- A server that sends no `permissions` is treated as "everything allowed".
