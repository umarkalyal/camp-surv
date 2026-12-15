# 01 - Instructions (Backend Auth Setup)

This document explains the backend auth system integrated into this project, what was copied/adapted, and how it maps to the surveillance project database.

## 1. Source and adaptation

- **Source copied/adapted from:** `/home/uni/final-year-project/umar-kalyal-fyp/petsentinal-ai/app/backend/`
- **Target project:** Campus Surveillance (SRS-based) — Flutter + PostgreSQL + Django
- **Main adaptation goal:** Keep the proven auth patterns (Django + DRF + SimpleJWT, password reset, token blacklist, consistent error format) but align the user/role model with this project's database structure (`notes/04-database-structure.md`).

## 2. What was integrated

### Kept/adapted patterns
- Django project/config structure (`config/`, `manage.py`, `apps/`)
- DRF + SimpleJWT authentication (access/refresh tokens)
- Token blacklist/logout and token revocation on password change/reset
- Password validation using Django validators
- Password reset request/confirm flow (email/console backend in dev)
- Consistent API error envelope via custom DRF exception handler
- Scoped throttling for auth endpoints
- CORS, PostgreSQL, `.env`-based configuration

### Removed PetSentinel-specific domain pieces
- `Area` model/endpoints
- `VetProfile` model/endpoints
- Vet verification endpoints (`/vets/...`)
- Owner/Vet/Admin role model

### Added/adapted for this project
- `User` model aligned to project schema fields: `username`, `email`, `first_name`, `last_name`, `phone_number`, `is_active`, `is_staff`, `is_superuser`, timestamps.
- `Role` model with SRS roles: `CSO`, `SECURITY_GUARD`, `SYSTEM_ADMIN`.
- `UserRole` model for user-role assignments (RBAC table), including `assigned_at` and `assigned_by`.
- Role-based permission classes: `IsCSORole`, `IsSecurityGuardRole`, `IsSystemAdminRole`, `IsCSOOrSystemAdmin`.
- Admin-only role endpoints: list roles, assign role to user.

## 3. Backend structure

```text
backend/
  manage.py
  requirements.txt
  .env.example
  .gitignore
  01-instructions.md
  02-how-to-run.md
  config/
    settings.py
    urls.py
    asgi.py
    wsgi.py
  apps/
    core/
      exceptions.py
      views.py
    accounts/
      models.py
      serializers.py
      views.py
      urls.py
      permissions.py
      admin.py
      migrations/
```

## 4. Database alignment (auth-related)

The auth implementation follows the planned schema in `notes/04-database-structure.md`:

| Planned table | Django model | Notes |
|---|---|---|
| `accounts_user` | `accounts.User` | Custom user with username login, email, profile fields, timestamps |
| `accounts_role` | `accounts.Role` | Role codes: `CSO`, `SECURITY_GUARD`, `SYSTEM_ADMIN` |
| `accounts_user_role` | `accounts.UserRole` | Many-to-many assignment with audit fields (`assigned_at`, `assigned_by`) |

> Note: Django also creates its own auth/admin/session/token-blacklist tables during migrations. Those are framework tables; the project-specific auth tables above are aligned with the DB plan.

## 5. Auth API endpoints

Base path: `/api/auth/`

| Method | Endpoint | Auth | Description |
|---|---|---:|---|
| POST | `/api/auth/register/` | No | Register a new user account |
| POST | `/api/auth/login/` | No | Obtain access/refresh tokens + user payload |
| POST | `/api/auth/refresh/` | No | Refresh access token |
| POST | `/api/auth/logout/` | Yes | Blacklist provided refresh token |
| GET/PATCH | `/api/auth/me/` | Yes | Get/update current user profile fields |
| POST | `/api/auth/password/change/` | Yes | Change password (revokes outstanding refresh tokens) |
| POST | `/api/auth/password/reset/` | No | Request password reset (sends uid/token by email; console in dev) |
| POST | `/api/auth/password/reset/confirm/` | No | Confirm reset with uid/token/new_password |
| GET | `/api/auth/roles/` | System Admin | List available roles |
| POST | `/api/auth/users/<user_id>/roles/` | System Admin | Assign role to user |

Utility endpoint:
- `GET /api/health/` — public health check.

## 6. Role model

SRS roles (section 2.3 / DB plan):
- **CSO** (`CSO`) — reviews alerts/logs, full operational visibility.
- **SECURITY_GUARD** (`SECURITY_GUARD`) — receives notifications, monitors incidents.
- **SYSTEM_ADMIN** (`SYSTEM_ADMIN`) — maintains software/config/users; manages system configuration.

Current auth implementation supports these role codes and role assignment through admin/system-admin API.

## 7. Important security notes

- Do not commit `.env` or real secrets.
- Change `SECRET_KEY` and set `DEBUG=False` in production.
- Use HTTPS/WSS in deployment.
- Public registration creates a user without privileged roles; assign roles through a System Admin.
- Password reset and auth endpoints are throttled (`auth: 30/min`).
- Password change/reset revokes outstanding refresh tokens.

## 8. Next implementation steps (after auth)

1. Create Django models/migrations for cameras, zones, incidents, alerts, and config tables from `04-database-structure.md`.
2. Add camera/zone CRUD APIs with RBAC.
3. Implement incident/alert APIs and WebSocket push (Django Channels).
4. Integrate AI engine workers for detection events.
5. Build Flutter client against these APIs.
