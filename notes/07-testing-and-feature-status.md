# 07 - Testing Guide + Feature Status

- created on: Wed Dec  9 12:42:27 AM PKT 2026
- project: Campus Sentinel (Django + PostgreSQL + Flutter)

## 1) Feature status (9 core features)

| # | Feature | Status | Notes |
|---|---|---:|---|
| 1 | Auth + roles (foundation) | Done | Register/login/JWT/me/password reset, RBAC roles (`CSO`, `SECURITY_GUARD`, `SYSTEM_ADMIN`) |
| 2 | Camera management | Done | Camera CRUD + filters + RBAC + Flutter UI |
| 3 | Live monitoring dashboard | Done (MVP) | Summary + camera grid/detail/preview; full RTSP embedding needs media gateway |
| 4 | Person detection (YOLO) | Not done | Can use pretrained `yolov8n.pt` (COCO person class), no training needed |
| 5 | Fight/violence detection | Partial | Upload/test endpoint + Flutter test page ready; model is pluggable (`.pt`), no live stream pipeline |
| 6 | Rule-based security events | Partial (foundation) | Zones + detection settings APIs exist; rule engine (crowd/intrusion/loitering) not implemented |
| 7 | Alerts & notifications | Done (MVP) | Alert records + incident-triggered dashboard/email attempt + SMS placeholder + Flutter alerts page; no WebSocket push/Twilio yet |
| 8 | Incident logging & evidence | Done | Incident create/list/detail/acknowledge/resolve + snapshot/clip upload |
| 9 | Admin/config & audit | Done (MVP) | User/role admin APIs, zones/settings config, audit logs + Flutter admin page |

**Remaining features:** **2 not done + 2 partial = 4 features need completion** (Features 4, 5, 6, 7 realtime/SMS hardening can also be improved).  
**Strictly remaining (not implemented as working feature):** Feature 4 only.  
**Practical remaining to complete MVP fully:** Features 4, 5 (live/model integration), 6 (rule engine), and 7 upgrades (WebSocket/Twilio).

---

## 2) What has been implemented (documented)

### Backend (Django/DRF + PostgreSQL)
- Auth: custom user, JWT login/refresh/logout, register, me, password change/reset, role assignment, admin user list/activate.
- Camera management: camera model + CRUD/list filters + status endpoint + summary endpoint.
- Incidents/evidence: incident model with snapshot/clip file storage, create/list/detail/acknowledge/resolve APIs.
- Alerts: alert model + auto alert creation on incident creation (dashboard + email attempt + SMS placeholder), list/mark-read APIs.
- Admin/config: zone model/API, detection settings model/API, audit log model/API, audit logging for key actions.
- Fight detection test: `POST /api/detection/fight/` accepts image/video upload and runs configured YOLO `.pt` model (`FIGHT_MODEL_PATH`).

### Frontend (Flutter)
- Public welcome page (`/`) with optional login.
- Auth pages: login/register/forgot password.
- Dashboard (`/home`) with module cards.
- Camera management UI (`/cameras`, create/edit).
- Live monitoring UI (`/monitoring`, summary + camera preview/detail).
- Incident logs UI (`/incidents`, create/detail/acknowledge/resolve, evidence upload/view).
- Alerts UI (`/alerts`).
- Admin/config UI (`/admin`) for users/roles, zones, settings, audit logs.
- Fight detection test UI (`/detect`) for uploading media and testing model.

### Docs/notes present
- `notes/progress/01-auth-integration.md`
- `notes/progress/02-feature-2-3-8-implementation.md`
- `notes/humanoid/01-core-features.md`
- this file: `notes/07-testing-and-feature-status.md`

---

## 3) Prerequisites for testing

### Backend setup
```bash
cd backend
python3 -m venv .venv
source .venv/bin/activate
pip install -r requirements.txt
cp .env.example .env   # if .env not already configured
# configure DB_* in .env and ensure PostgreSQL is running
.venv/bin/python manage.py migrate
.venv/bin/python manage.py createsuperuser
.venv/bin/python manage.py runserver
```

Backend base URL: `http://localhost:8000`

### Frontend setup
```bash
cd frontend
flutter pub get
flutter run -d chrome --dart-define=API_BASE=http://localhost:8000
```

### Test users/roles
- Create superuser/admin via Django command or admin panel.
- Use `/admin` (Django admin) or app Admin page/API to assign roles:
  - `CSO`
  - `SECURITY_GUARD`
  - `SYSTEM_ADMIN`

---

## 4) How to test each function completely

## Feature 1 — Auth + roles
**Backend API tests**
1. Register: `POST /api/auth/register/` with username/email/password.
2. Login: `POST /api/auth/login/` -> verify `access`, `refresh`, `user`.
3. Profile: `GET /api/auth/me/` with Bearer token.
4. Refresh: `POST /api/auth/refresh/`.
5. Change password: `POST /api/auth/password/change/`.
6. Password reset: `POST /api/auth/password/reset/` then `/api/auth/password/reset/confirm/`.
7. Role assignment (admin): `POST /api/auth/users/{id}/roles/` with `{"role_code":"CSO"}`.
8. User admin: `GET /api/auth/users/`, `PATCH /api/auth/users/{id}/` (`is_active` false/true).

**Frontend UI tests**
1. Open `/` welcome page (no login required).
2. Register a new user, confirm redirect to home.
3. Logout, login again.
4. Test forgot-password flow.
5. Login as SYSTEM_ADMIN and open `/admin` -> Users & Roles tab: assign role, deactivate/activate user.

**Pass criteria**
- Tokens work, protected routes require login, role APIs are admin-only.

## Feature 2 — Camera management
**Backend API tests**
1. Create camera (SYSTEM_ADMIN): `POST /api/cameras/`.
2. List/filter: `GET /api/cameras/?search=gate&status=ACTIVE&is_active=true`.
3. Retrieve: `GET /api/cameras/{id}/`.
4. Update: `PATCH /api/cameras/{id}/`.
5. Status update: `POST /api/cameras/{id}/set-status/` with `{"status":"OFFLINE"}`.
6. Delete camera with no incidents: `DELETE /api/cameras/{id}/`.
7. Delete camera linked to incidents: expect `409` and camera deactivated (not hard-deleted).

**Frontend UI tests**
1. Login as SYSTEM_ADMIN.
2. Open Dashboard -> Camera Management.
3. Add camera (valid RTSP/HTTP URL, unique code).
4. Edit camera, change status/enabled.
5. Search/filter list.
6. Delete camera (observe deactivation message if linked incidents).

**Pass criteria**
- CRUD works, validation works, non-admin cannot manage, stream URL hidden from non-admin reads.

## Feature 3 — Live monitoring dashboard
**Backend API tests**
1. `GET /api/cameras/summary/` returns total/active/inactive/by_status.
2. `GET /api/cameras/` returns cameras for monitoring grid.

**Frontend UI tests**
1. Open Dashboard -> Live Monitoring.
2. Verify summary cards match camera data.
3. Open a camera detail panel.
4. For HTTP/HTTPS preview URL, confirm image/stream preview attempt.
5. For RTSP URL, confirm fallback message is shown.

**Pass criteria**
- Dashboard loads, counts correct, camera details open, refresh works.

## Feature 4 — Person detection (YOLO pretrained) (not done yet)
**When implementing, test like this**
1. Put `yolov8n.pt` in backend/models (or allow auto-download).
2. Run endpoint/worker on image/video containing people with `classes=[0]`.
3. Verify detections return person boxes/confidence and count.
4. Run on empty scene -> no false person detections (reasonable threshold).
5. For stream mode: verify sampled frames processed and incidents/evidence created only when rule triggers.

**Pass criteria**
- Person-only detections work on sample media and camera frames.

## Feature 5 — Fight/violence detection (partial)
**Backend API tests**
1. Without model file: `POST /api/detection/fight/` with file -> expect clear `model_not_found` error.
2. Install ML deps: `pip install -r backend/requirements.txt` (includes CPU-only PyTorch + ML packages).
3. Place model at `backend/models/fight.pt` (or set `FIGHT_MODEL_PATH`).
4. Upload test image: verify JSON (`fight_detected`, `max_confidence`, `detections`).
5. Upload test video: verify `frames_analyzed` and detections.

**Frontend UI tests**
1. Open `/detect` from welcome page (no login required).
2. Select image/video and click Run detection.
3. Confirm result card shows detected/not detected and details.

**Pass criteria**
- Endpoint handles missing model gracefully; with model it returns detections for media.

## Feature 6 — Rule-based security events (partial foundation)
**Current test (foundation only)**
1. Create/list zones: `POST/GET /api/zones/`.
2. Create/list detection settings: `POST/GET /api/detection-settings/`.
3. Verify RBAC (staff read, admin write).

**When rule engine is implemented, test**
1. Intrusion: person enters restricted zone polygon -> incident/alert created.
2. Crowd: person count > threshold -> crowd incident.
3. Loitering: tracked person stays > N seconds -> loitering incident.
4. Dedupe/cooldown: repeated frames do not spam duplicate incidents.

## Feature 7 — Alerts & notifications
**Backend API tests**
1. Create an incident (`POST /api/incidents/`) -> alerts auto-created.
2. List alerts: `GET /api/alerts/`.
3. Filter unread: `GET /api/alerts/?unread=true`.
4. Mark one read: `POST /api/alerts/{id}/mark-read/`.
5. Mark all read: `POST /api/alerts/mark-all-read/`.
6. Check email attempt in dev console (console email backend).

**Frontend UI tests**
1. Open Dashboard -> Alerts.
2. Confirm incident-generated alerts appear.
3. Toggle unread-only.
4. Mark one/all as read.

**Pass criteria**
- Incident creation generates alerts; alert list/read actions work.

## Feature 8 — Incident logging & evidence storing
**Backend API tests**
1. Create incident with snapshot/clip (multipart): `POST /api/incidents/`.
2. List/filter: `GET /api/incidents/?type=VIOLENCE&status=OPEN`.
3. Retrieve detail: `GET /api/incidents/{id}/`.
4. Acknowledge: `POST /api/incidents/{id}/acknowledge/`.
5. Resolve: `POST /api/incidents/{id}/resolve/` with note/false_positive.
6. Confirm media file is saved under `backend/media/incidents/...` and served in dev.

**Frontend UI tests**
1. Open Incident Logs.
2. Log incident, attach snapshot/clip.
3. Open incident detail and verify evidence preview/link.
4. Acknowledge then resolve incident.
5. Test filters (type/status/search).

**Pass criteria**
- Evidence uploads stored and visible; status workflow works; history preserved.

## Feature 9 — Admin/config & audit
**Backend API tests**
1. List users/roles (admin): `/api/auth/users/`, `/api/auth/roles/`.
2. Assign role and toggle active.
3. Create/list zones and detection settings.
4. Perform actions (create camera/incident/resolve) then `GET /api/audit-logs/`.
5. Verify non-admin cannot access admin-only endpoints.

**Frontend UI tests**
1. Login as SYSTEM_ADMIN -> Dashboard -> Admin / Config.
2. Users & Roles tab: assign role, activate/deactivate.
3. Zones tab: create/delete zone.
4. Detection Settings tab: add global default.
5. Audit Logs tab: confirm recent actions appear.

**Pass criteria**
- Admin can manage config/users; audit trail records key actions.

---

## 5) Quick smoke test (end-to-end)

1. Login as admin.
2. Create camera.
3. Open Live Monitoring and verify camera appears.
4. Log a violence incident with snapshot.
5. Check Alerts page (alert created).
6. Open Incident detail, acknowledge and resolve.
7. Open Admin -> Audit Logs and confirm actions were recorded.

This validates the main implemented chain: **camera -> incident/evidence -> alert -> audit**.