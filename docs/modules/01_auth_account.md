# 01 — Auth & Account

**Phase:** Launch · **Tasks:** APP-AUTH-01…08

## Purpose
Subscriber (business owner) signs up and logs in with email + password. One login = one
subscriber account. End clients never log in. The owner can add users with roles, see `22_users_roles.md`.

## Screens
| Screen | Notes |
|---|---|
| Splash | Reads token from secure storage → `GET /auth/me` → route to Dashboard / Select Company / Login |
| Login | Email, password, show/hide, "Forgot password?", "Create account" |
| Register | Name, business name, email, mobile (required, unique across users), password, confirm password, accept Terms & Privacy (links) |
| Forgot password | Email → server sends reset link; success message regardless of email existence |
| Profile | Name, email (read-only or with verification as per API), mobile (unique); change password |
| Change password | Settings → Account → Change password (also admin Account tab). Current, new, confirm, show/hide. New must differ from current. Server signs out other devices and emails the owner. "Forgot current password?" sends a reset link to the signed-in email |
| Delete account | Required by Apple; double confirmation + password; calls `POST /auth/delete-account` |
| Logout | Confirm → `POST /auth/logout` → wipe local state |

## Rules
- `device_name` sent at login = "<platform> <model>" for token management on the web panel.
- Token in `flutter_secure_storage` only (see SECURITY.md).
- 401 anywhere → session cleared → Login with message.
- Email verification: follow web repo (if required, show "Verify your email" screen with resend).
- **The app never mentions plans, prices or upgrading, in any screen or message (Akash, 25 Dec).** Screens an account does
  not have (`unavailable` in `/auth/me`) are left out silently; `NOT_AVAILABLE` shows a neutral message.

## Validation
Email format; password min 8 chars with letters + numbers (match server); confirm matches.

## Edge cases
- Login on a second device: allowed (multiple tokens).
- Server unreachable at splash with a stored token: show retry screen, do not log out.
