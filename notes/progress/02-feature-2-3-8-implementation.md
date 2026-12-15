# 02 - Features 2, 3, 8 Implementation

- created on: Wed Dec  9 12:18:36 AM PKT 2026
- scope: Camera Management, Live Monitoring Dashboard, Incident Logging & Evidence Storing

## Summary

| Feature | Status | Notes |
|---|---|---|
| 2. Camera management | Implemented | Backend CRUD + RBAC + Flutter management UI |
| 3. Live monitoring dashboard | Implemented (MVP) | Summary + camera grid + detail/preview; RTSP needs gateway for full embedded playback |
| 8. Incident logging & evidence storing | Implemented | Incident APIs + evidence upload/storage + Flutter log/detail/resolve UI |

---

## Feature 2 — Camera Management

### Backend
- **Model:** `backend/apps/cameras/models.py` (`cameras_camera`)
  - Fields: `name`, `code` (unique), `location_name`, `description`, `stream_url`, `stream_type` (`RTSP/HTTP/FILE/WEBCAM`), `status` (`ACTIVE/INACTIVE/OFFLINE/ERROR`), `is_active`, `last_heartbeat_at`, `created_by`, `created_at`, `updated_at`.
- **API:** `backend/apps/cameras/views.py` (DRF `ModelViewSet`, registered at `/api/cameras/`)
  - `GET /api/cameras/` — list (supports `search`, `status`, `stream_type`, `is_active`, `location`, pagination)
  - `POST /api/cameras/` — create camera
  - `GET /api/cameras/{id}/` — retrieve
  - `PATCH/PUT /api/cameras/{id}/` — update
  - `DELETE /api/cameras/{id}/` — delete; if camera has linked incidents, returns `409` and deactivates camera instead of deleting history
  - `POST /api/cameras/{id}/set-status/` — update status
- **Permissions/RBAC:**
  - Read (`list/retrieve/summary`): `CSO`, `SECURITY_GUARD`, `SYSTEM_ADMIN`
  - Write/manage (`create/update/delete/set-status`): `SYSTEM_ADMIN` only
- **Validation/robustness:** `backend/apps/cameras/serializers.py`
  - Normalizes code to uppercase and validates uniqueness.
  - Validates required fields and stream URL format (`rtsp/rtsps/http/https/rtmp/file://` or webcam index).
  - Hides `stream_url` from non-system-admin users.
- **Admin:** `backend/apps/cameras/admin.py` registered.

### Frontend
- `frontend/lib/features/cameras/camera_models.dart` — camera model.
- `frontend/lib/features/cameras/cameras_repository.dart` — API calls.
- `frontend/lib/features/cameras/cameras_list_page.dart` — list/search/filter, status actions, edit/delete.
- `frontend/lib/features/cameras/camera_form_page.dart` — create/edit camera form.

### Routes
- `/cameras` (protected)
- `/cameras/new` (protected)
- `/cameras/:id/edit` (protected)

---

## Feature 3 — Live Monitoring Dashboard (MVP)

### Backend
- Added summary endpoint in `backend/apps/cameras/views.py`:
  - `GET /api/cameras/summary/`
  - Returns: `total`, `active`, `inactive`, `by_status` (`ACTIVE/INACTIVE/OFFLINE/ERROR`)

### Frontend
- `frontend/lib/features/monitoring/live_monitoring_page.dart`
  - Overview stat cards (total/active/offline/error/inactive).
  - Camera monitoring grid with status, location, type, enabled state.
  - Camera detail panel with metadata and preview.
  - Preview behavior:
    - HTTP/HTTPS URL: attempts inline preview via `Image.network` (works for image/MJPEG-style endpoints).
    - RTSP/FILE/Webcam/hidden URL: shows fallback message (RTSP needs gateway/external player; URL hidden for non-admin).

### Route
- `/monitoring` (protected)

### MVP limitation
- Native RTSP playback is not embedded in Flutter. Full RTSP live viewing should use a backend media gateway (RTSP -> HLS/WebRTC/MJPEG) and a player widget.

---

## Feature 8 — Incident Logging & Evidence Storing

### Backend
- **Model:** `backend/apps/incidents/models.py` (`incidents_incident`)
  - Core fields: `camera` (FK), `type`, `severity`, `status`, `description`, `occurred_at`, `confidence` (0–1), `metadata`.
  - Evidence fields: `snapshot` (`jpg/jpeg/png`), `clip` (`mp4/avi/mov/mkv/webm`).
  - Workflow fields: `acknowledged_by/acknowledged_at`, `resolved_by/resolved_at`, `resolution_note`.
  - History preserved (no update/delete API).
- **API:** `backend/apps/incidents/views.py` (`/api/incidents/`)
  - `GET /api/incidents/` — list (filters: `type`, `status`, `severity`, `camera`, `search`, `occurred_from`, `occurred_to`)
  - `POST /api/incidents/` — create incident (multipart upload supported for snapshot/clip)
  - `GET /api/incidents/{id}/` — detail
  - `POST /api/incidents/{id}/acknowledge/` — mark open incident acknowledged
  - `POST /api/incidents/{id}/resolve/` — resolve or mark false positive with note
- **Permissions:** staff roles (`CSO`, `SECURITY_GUARD`, `SYSTEM_ADMIN`).
- **Evidence storage:** files saved under `backend/media/incidents/...`; dev serving enabled via Django media config.

### Frontend
- `frontend/lib/features/incidents/incident_models.dart` — incident model (normalizes media URLs).
- `frontend/lib/features/incidents/incidents_repository.dart` — list/get/create/acknowledge/resolve API calls.
- `frontend/lib/features/incidents/incidents_list_page.dart` — filters + incident list.
- `frontend/lib/features/incidents/incident_form_page.dart` — log incident and attach snapshot/clip evidence.
- `frontend/lib/features/incidents/incident_detail_page.dart` — view details/evidence, acknowledge/resolve.

### Routes
- `/incidents` (protected)
- `/incidents/new` (protected)
- `/incidents/:id` (protected)

---

## Navigation integration

Home dashboard (`frontend/lib/features/home/home_page.dart`) now includes:
- **Live Monitoring** -> `/monitoring`
- **Camera Management** -> `/cameras`
- **Fight Detection Test** -> `/detect`
- **Incident Logs** -> `/incidents`

## Validation/checks performed

- Backend syntax checks: `python3 -m py_compile` passed for changed camera/incident modules.
- Migrations generated/applied for cameras and incidents (`0001_initial` each).
- Frontend: `flutter analyze lib` passed with no errors/warnings (only existing info-level deprecations from current Flutter setup).

## How to test quickly

1. Start backend (DB + migrations + runserver) and login as admin/staff user.
2. Create a camera in **Camera Management**.
3. Open **Live Monitoring** to confirm summary and camera card/detail.
4. Open **Incident Logs** -> **Log incident**, attach snapshot/clip, save.
5. Open incident detail to verify evidence preview/link and use **Acknowledge/Resolve**.
