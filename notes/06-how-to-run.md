# 02 - How to Run (Backend)

This guide covers local setup and running the Django backend for the campus surveillance project.

## 1. Prerequisites

- Python 3.10+ (recommended 3.11/3.12)
- PostgreSQL 14+ (local install or Docker)
- `pip` and `venv`
- Git

## 2. Clone and enter backend

From the project root:

```bash
cd backend
```

## 3. Create and activate virtual environment

### Linux / macOS
```bash
python3 -m venv .venv
source .venv/bin/activate
```

### Windows (PowerShell)
```powershell
python -m venv .venv
.venv\Scripts\Activate.ps1
```

## 4. Install dependencies

```bash
pip install --upgrade pip
pip install -r requirements.txt
```

## 5. Configure environment variables

Create a `.env` file from the example:

```bash
cp .env.example .env
```

Edit `.env` and set at minimum:

```env
SECRET_KEY=your-strong-secret-key
DEBUG=True
ALLOWED_HOSTS=localhost,127.0.0.1

DB_NAME=campus_surveillance
DB_USER=postgres
DB_PASSWORD=your_db_password
DB_HOST=localhost
DB_PORT=5432
```

## 6. Create PostgreSQL database

Make sure PostgreSQL is running, then create the database.

### Using psql
```bash
psql -U postgres -h localhost -c "CREATE DATABASE campus_surveillance;"
```

If your Postgres user/password differ, update `.env` accordingly.

## 7. Run migrations

```bash
python manage.py makemigrations
python manage.py migrate
```

This creates Django framework tables and the project auth tables (`accounts_user`, `accounts_role`, `accounts_user_role`, token blacklist tables, etc.).

## 8. Create an admin/superuser

```bash
python manage.py createsuperuser
```

Enter `username`, `email`, and `password` when prompted.

## 9. Run the development server

```bash
python manage.py runserver
```

Backend will be available at:
- API base: `http://127.0.0.1:8000/`
- Health check: `http://127.0.0.1:8000/api/health/`
- Admin: `http://127.0.0.1:8000/admin/`

## 10. Quick auth smoke test

### Register
```bash
curl -X POST http://127.0.0.1:8000/api/auth/register/ \
  -H "Content-Type: application/json" \
  -d '{
    "username": "guard1",
    "email": "guard1@example.com",
    "password": "StrongPass123!",
    "first_name": "Security",
    "last_name": "Guard",
    "phone_number": "03001234567"
  }'
```

### Login
```bash
curl -X POST http://127.0.0.1:8000/api/auth/login/ \
  -H "Content-Type: application/json" \
  -d '{
    "username": "guard1",
    "password": "StrongPass123!"
  }'
```

### Current user profile (replace TOKEN)
```bash
curl http://127.0.0.1:8000/api/auth/me/ \
  -H "Authorization: Bearer TOKEN"
```

## 11. Assigning roles (System Admin)

Default roles are `CSO`, `SECURITY_GUARD`, `SYSTEM_ADMIN`.

1. Log into Django admin as superuser: `http://127.0.0.1:8000/admin/`
2. Create/view roles in **Roles**.
3. Assign roles to users via **User roles** inline on the user page, or via API.

### Role assignment API (System Admin token required)
```bash
curl -X POST http://127.0.0.1:8000/api/auth/users/<USER_ID>/roles/ \
  -H "Authorization: Bearer ADMIN_TOKEN" \
  -H "Content-Type: application/json" \
  -d '{"role_code": "SECURITY_GUARD"}'
```

## 12. Password reset flow (dev)

With default console email backend, reset email content is printed in the terminal running `runserver`.

1. `POST /api/auth/password/reset/` with `{"email":"..."}`
2. Copy `uid` and `token` from terminal output
3. `POST /api/auth/password/reset/confirm/` with:

```json
{
  "uid": "<uid>",
  "token": "<token>",
  "new_password": "NewStrongPass123!"
}
```

## 13. Common issues

- **`ModuleNotFoundError: django`** — virtual environment not activated or dependencies not installed.
- **DB connection errors** — verify Postgres is running and `.env` DB credentials match.
- **`SECRET_KEY` errors** — ensure `.env` exists and `SECRET_KEY` is set (or use dev default in settings only for local testing).
- **Migration conflicts after model changes** — review migrations carefully; avoid deleting migration history in shared environments.
- **CORS issues from Flutter/web client** — set `DEBUG=True` for local dev or configure `CORS_ALLOWED_ORIGINS`.
