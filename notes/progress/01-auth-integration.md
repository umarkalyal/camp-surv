# 01 - Auth System Integration (Initial Backend Setup)

- created at: Sun Nov 22 09:03:34 PM PKT 2026
- scope: Copy and integrate auth system from PetSentinel backend, adapted to this project's SRS/database structure

## 1. Source used

Auth/backend patterns were copied and adapted from:

- `/home/uni/final-year-project/umar-kalyal-fyp/petsentinal-ai/app/backend/`

Key source files reviewed/adapted:
- `config/settings.py`, `config/urls.py`, `config/asgi.py`, `config/wsgi.py`
- `apps/accounts/models.py`, `serializers.py`, `views.py`, `urls.py`, `permissions.py`, `admin.py`
- `apps/core/exceptions.py`, `apps/core/views.py`
- `manage.py`, requirements/env patterns

## 2. What has been done

### Backend scaffold created
- Created Django backend structure under `backend/`.
- Added project config (`config/`), core app (`apps/core`), accounts app (`apps/accounts`), and `manage.py`.
- Added `backend/requirements.txt`, `backend/.env.example`, `backend/.gitignore`.

### Auth system integrated and adapted
- Implemented custom `User` model aligned with `notes/04-database-structure.md`:
  - `username`, `email`, `first_name`, `last_name`, `phone_number`, `is_active`, `is_staff`, `is_superuser`, `created_at`, `updated_at`
- Implemented RBAC tables/models aligned with DB plan:
  - `Role` (`CSO`, `SECURITY_GUARD`, `SYSTEM_ADMIN`)
  - `UserRole` (user-role assignment with `assigned_at`, `assigned_by`)
- Implemented JWT auth with SimpleJWT:
  - register, login, refresh, logout
  - current user profile (`/me`)
  - password change
  - password reset request/confirm
  - token blacklisting/revocation on logout/password change/reset
- Added role-based permission classes and admin role-management endpoints:
  - `GET /api/auth/roles/` (System Admin)
  - `POST /api/auth/users/<user_id>/roles/` (System Admin)
- Added consistent DRF error response handler (`apps.core.exceptions.api_exception_handler`).
- Added health endpoint: `GET /api/health/`.

### Project-specific adaptation decisions
- Removed PetSentinel-specific domain logic: `Area`, `VetProfile`, vet verification flows, owner/vet/admin roles.
- Mapped roles to SRS roles: CSO, Security Guard, System Administrator.
- Kept register endpoint simple (creates user without privileged role assignment); roles should be assigned by System Admin.

### Documentation added
- `backend/01-instructions.md` — integration details, DB alignment, endpoint summary, security notes.
- `backend/02-how-to-run.md` — local setup, env, PostgreSQL, migrations, runserver, smoke tests.
- `progress/01-auth-integration.md` — this progress log.

## 3. Files/folders created (main)

```text
backend/
  01-instructions.md
  02-how-to-run.md
  .env.example
  .gitignore
  manage.py
  requirements.txt
  config/
    __init__.py
    asgi.py
    settings.py
    urls.py
    wsgi.py
  apps/
    __init__.py
    core/
      __init__.py
      apps.py
      exceptions.py
      views.py
    accounts/
      __init__.py
      admin.py
      apps.py
      migrations/
        __init__.py
      models.py
      permissions.py
      serializers.py
      urls.py
      views.py
progress/
  01-auth-integration.md
```

## 4. What is not done yet / next steps

- No migrations generated/run in this environment yet (run `python manage.py makemigrations && python manage.py migrate` locally after env/DB setup).
- No `.env` with real credentials committed (use `.env.example`).
- Database tables beyond auth (cameras, zones, incidents, alerts, config, audit, media) are not implemented yet; see `notes/04-database-structure.md`.
- RBAC is implemented at auth/role level; endpoint-level permissions for future camera/incident APIs still need to be added.
- Flutter frontend integration and AI/video pipeline are pending (see `notes/03-project-phases.md`).

## 5. Validation status

- Files created and adapted successfully.
- Static code review pass completed for obvious structure/import issues during integration.
- Runtime validation (install deps, migrate, runserver, API smoke tests) should be performed in a local environment with PostgreSQL configured per `backend/02-how-to-run.md`.
