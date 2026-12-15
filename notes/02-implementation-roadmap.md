# 02 - Implementation Roadmap (SRS-Based)

- created at: Sat Nov 21 09:02:51 AM PKT 2026
- based on: [`SRS-1.pdf`](../SRS-1.pdf) — *Real-Time AI Surveillance and Response System for University Campus Security* (v1.0)
- requested core stack: **Flutter**, **PostgreSQL**, **Django**

> Note: The SRS references YOLOv8, OpenCV, PyTorch, and Flask/FastAPI. This roadmap maps the product/backend/API layer to **Django** (instead of Flask/FastAPI) while keeping the required AI/CV libraries, and uses **Flutter** for the client/dashboard. Real-time video AI also requires a few supporting components (noted below).

---

## 1. Goals and SRS scope recap

### 1.1 Core objective
Build an AI-powered campus surveillance platform that ingests CCTV/IP camera feeds, detects suspicious activity in near real time, and alerts security personnel through a dashboard and notifications.

### 1.2 SRS functional coverage to deliver
| Area | SRS refs | What to build |
|---|---|---|
| Video capture/streaming | REQ-1, REQ-2 | Ingest live feeds from one/many cameras |
| Person/object detection | REQ-3, REQ-4 | YOLOv8-based detection with bounding boxes |
| Crowd & loitering | REQ-5, REQ-6, REQ-7 | People counting, crowd-threshold alerts, loitering in zones |
| Intrusion | REQ-8, REQ-9 | Restricted-zone violation detection and alerts |
| Alerts & notifications | REQ-10, REQ-11 | Email + SMS (Twilio) + dashboard alerts |
| Dashboard & logging | REQ-12, REQ-13 | Live monitoring UI, incident/alert history |
| Violence detection | Product function (2.2) | Behavior/event detection pipeline (see Phase 6) |

### 1.3 Non-functional targets (SRS section 5)
- Near real-time processing; alert delay target **≤ 2 seconds** (NFR/perf).
- Continuous **24/7** operation.
- Minimize false alerts; safe/corruption-free incident storage.
- Authenticated, authorized access; secure communication.
- Reliability, scalability, maintainability, accuracy, availability, usability.

### 1.4 Known TBDs (Appendix C)
Finalize early: camera count/types, GPU/server hardware, crowd thresholds, deployment locations/campus zones.

---

## 2. Stack mapping and architecture

### 2.1 How the requested stack fits
| Layer | Technology | Responsibility |
|---|---|---|
| Client / dashboard | **Flutter** | Web/desktop/mobile app for CSO, guards, admin: login, live views, alert feed, incident history, camera/zone/user management UI |
| Backend / API | **Django** (+ Django REST Framework) | Auth/RBAC, business logic, CRUD APIs, configuration, incident persistence, orchestration endpoints |
| Database | **PostgreSQL** | Users/roles, cameras, zones, detections/events, incidents, alerts, notification logs, snapshots metadata, audit data |
| AI / video processing | **Python + OpenCV + PyTorch + Ultralytics YOLOv8** | RTSP/camera ingestion, frame inference, tracking, rule evaluation, annotated snapshots/streams (runs as dedicated workers/services alongside Django) |

### 2.2 Supporting components (recommended/required in practice)
These are not replacements for the core stack but are needed to satisfy real-time, async, and streaming requirements:
- **Django Channels** (+ ASGI server like Daphne/Uvicorn): WebSocket push for real-time dashboard alerts/live event updates.
- **Redis**: Channels layer, caching, Celery broker/result backend (as needed).
- **Celery** (or Django-Q/RQ): background jobs — send email/SMS, generate/export reports, heavy post-processing, housekeeping.
- **Media/stream handling**: FFmpeg/GStreamer, RTSP camera access; optional MediaMTX/RTSP-to-WebRTC/HLS gateway or MJPEG endpoint for browser/app viewing.
- **Object storage / filesystem**: store incident snapshots/video clips (local volume, MinIO/S3-compatible, or NAS) with paths/URLs in Postgres.
- **Twilio SDK** for SMS (REQ-11), SMTP/email backend for email (REQ-10).

### 2.3 High-level architecture
1. **CCTV/IP cameras** publish RTSP/HTTP streams on the campus network.
2. **AI inference workers** (Python services) subscribe to camera streams, run YOLOv8 detection + tracking + rule logic (crowd/loiter/intrusion/violence), and emit events.
3. On a valid event: worker persists **incident + snapshot/clip metadata** to Postgres (directly or via Django internal API/service layer), and triggers notifications.
4. **Django backend** exposes REST APIs, enforces auth/roles, manages configuration (cameras, zones, thresholds), and pushes real-time alerts via **WebSockets**.
5. **Flutter client** consumes REST + WebSocket APIs to show live monitoring, alerts, and logs to authorized users.
6. **Notification channels**: in-app/WebSocket, email (SMTP), SMS (Twilio) with deduplication/throttling to avoid alert storms.

### 2.4 Repository/workspace layout (suggested)
```text
/ (repo root)
  backend/            # Django project (api, auth, incidents, cameras, notifications apps)
  ai_engine/          # Inference workers: stream ingest, detection, tracking, rules
  mobile/             # Flutter app (or frontend/)
  infra/              # docker-compose, env templates, nginx, media gateway configs
  docs/               # architecture diagrams, deployment/runbooks
  notes/              # research and planning notes
```

---

## 3. Step-by-step roadmap

### Phase 0 — Discovery, requirements clarification, and design (Week 1)
1. **Re-read and baseline SRS**: confirm in-scope features, REQ-1..REQ-13, NFRs, user classes (CSO, Security Guard, System Administrator).
2. **Resolve/track TBDs** (Appendix C): camera count/models/protocols (RTSP URLs), deployment sites, GPU availability, initial crowd/loiter thresholds, restricted-zone definitions.
3. **Define MVP vs full scope**:
   - *MVP*: auth, camera registry, single/multi-stream ingestion, person detection + bounding boxes/snapshots, basic intrusion/crowd rules, dashboard + alert history + email/in-app alerts, incident logging.
   - *Later*: loitering duration logic hardening, violence detection model, SMS, multi-site scaling, analytics.
4. **Produce architecture artifacts** (SRS Appendix B): system architecture, use-case, sequence (event → detect → alert), class/ER diagram.
5. **Decide streaming strategy for Flutter** (critical): MJPEG/proxied stream vs HLS/WebRTC gateway vs showing snapshots + metadata with native player for RTSP (platform-dependent). Pick one for MVP and document tradeoffs.
6. **Set up project tracking**: backlog mapped to REQs, milestones, definition of done, coding standards.

**Exit criteria:** signed-off scope/MVP, architecture diagram, ERD draft, environment plan.

---

### Phase 1 — Repository, tooling, and local infrastructure (Week 1–2)
1. **Initialize repo structure** (`backend/`, `ai_engine/`, `mobile/`, `infra/`).
2. **Backend bootstrap**:
   - Create Django project (e.g. `config`) and apps: `accounts`, `cameras`, `monitoring`, `incidents`, `alerts`.
   - Add Django REST Framework, environment config (`django-environ`/`.env`), lint/format (ruff/black/isort) and basic tests.
3. **Database setup**:
   - Install/run PostgreSQL locally (native or Docker).
   - Configure Django `DATABASES` for Postgres; run initial migrations.
4. **Flutter bootstrap**:
   - `flutter create` app; set up folder structure (features/core), state management (e.g. Riverpod/Bloc/Provider), routing, HTTP client (Dio/http), secure token storage.
5. **Dev infrastructure** (`docker-compose` recommended): Postgres, Redis (for Channels/Celery), and optional media gateway placeholder.
6. **Secrets/config hygiene**: `.env.example`, never commit credentials (DB, SMTP, Twilio, RTSP URLs). Add `.gitignore` entries.
7. **CI skeleton** (optional but recommended): lint + tests for Django and Flutter.

**Exit criteria:** `django runserver`, Flutter app, and Postgres all run locally; migrations apply cleanly.

---

### Phase 2 — Data model and PostgreSQL schema (Week 2)
Design models to satisfy incident logging, user/camera records, and auditability (SRS 6, REQ-13).

1. **`accounts`**
   - Custom `User` (or profile) with roles: `CSO`, `SECURITY_GUARD`, `SYSTEM_ADMIN`.
   - Fields: name, email/username, phone (for SMS routing if needed), is_active, timestamps.
2. **`cameras`**
   - `Camera`: name/code, location/building, stream URL/RTSP endpoint, type (CCTV/IP/webcam), status, is_active.
   - `Zone` / `RestrictedArea`: polygon or rectangle coordinates relative to frame/camera, type (`restricted`, `monitoring`), associated camera, active flag.
3. **`incidents` / monitoring**
   - `Incident`/`Event`: type (`PERSON_DETECTED`, `CROWD`, `LOITERING`, `INTRUSION`, `VIOLENCE`, etc.), severity, camera FK, zone FK (nullable), timestamp, confidence/metadata (JSON), snapshot_path/URL, clip_path/URL (optional), status (`open/acknowledged/resolved`).
   - `DetectionLog` (optional granular): per-frame/per-event counts, people_count, bounding boxes summary if needed.
4. **`alerts`**
   - `Alert`: incident FK, channel (`DASHBOARD`, `EMAIL`, `SMS`), recipient/role target, status (`pending/sent/failed`), provider response, sent_at, dedupe key/cooldown window.
5. **Migrations & indexes**: index on timestamps, camera, incident type/status for fast dashboard/log queries.
6. **Admin/site management**: register models in Django Admin for SYSTEM_ADMIN operations during early phases.

**Exit criteria:** ERD implemented as migrations; sample data can be created; basic queries for recent incidents by camera/type work.

---

### Phase 3 — Backend API, authentication, and RBAC (Week 2–3)
1. **Authentication**: implement token/JWT auth (e.g. SimpleJWT) or session auth suitable for Flutter clients; login/logout/refresh/me endpoints.
2. **Authorization (SRS 2.3, 5.3, 5.5)**:
   - CSO: full/admin-level read + review/acknowledge, reports.
   - Security Guard: receive/view alerts and incidents, monitor assigned views.
   - System Administrator: manage users, cameras, zones, thresholds/system config.
   - Enforce object/action-level permissions in DRF views/viewsets.
3. **Core REST APIs** (DRF):
   - `/api/auth/*` (login, refresh, profile)
   - `/api/cameras/`, `/api/zones/` (CRUD, admin-only for writes)
   - `/api/incidents/`, `/api/alerts/` (list/filter by time/camera/type/status, detail, acknowledge/resolve)
   - `/api/dashboard/summary/` (counts, recent alerts, camera status)
   - `/api/config/thresholds/` (crowd limit, loiter time, etc.)
4. **Validation & safety**: strict serializers, input validation for zone geometry/thresholds, pagination/filtering for logs.
5. **Auditability**: record who acknowledged/resolved incidents and config changes (simple audit fields/log table).
6. **API documentation**: OpenAPI/Swagger (drf-spectacular) for Flutter integration.

**Exit criteria:** Authenticated Flutter/API client can log in by role and perform permitted CRUD/read operations securely.

---

### Phase 4 — Camera ingestion and AI detection pipeline (Week 3–5)
This is the core of the SRS (REQ-1..REQ-9) and the most technically demanding part.

1. **AI environment setup (`ai_engine/`)**:
   - Python venv, install OpenCV, PyTorch (CUDA build if GPU), Ultralytics YOLOv8, numpy, etc.
   - Verify GPU access (`torch.cuda.is_available()`), select model variant (e.g. yolov8n/s/m) based on hardware vs accuracy.
2. **Stream ingestion (REQ-1, REQ-2)**:
   - Build a camera worker that reads RTSP/HTTP streams via OpenCV/FFmpeg with reconnect/backoff and health status updates.
   - Support multiple cameras via multiprocessing/one worker per camera or a managed pool; make concurrency configurable.
3. **Person/object detection (REQ-3, REQ-4)**:
   - Run YOLOv8 inference per frame (or sampled frames) to detect `person` class.
   - Produce bounding boxes, confidence, and frame annotations/snapshots for evidence.
4. **Tracking & counting (REQ-5 foundation)**:
   - Integrate a tracker (e.g. ByteTrack/BoT-SORT via Ultralytics tracking) to maintain IDs across frames for counting, loitering, and zone dwell time.
5. **Rule engines (config-driven, thresholds stored in Postgres/config)**:
   - **Crowd detection (REQ-5, REQ-6):** count unique persons in frame/zone; trigger when count > threshold for N consecutive frames/seconds (debounce to reduce false alerts).
   - **Intrusion (REQ-7/REQ-8/REQ-9):** define restricted zones (polygons) per camera; detect when a tracked person centroid/bbox intersects zone.
   - **Loitering (REQ-7):** track dwell time of a person ID within a zone; alert if exceeds configured duration.
6. **Violence detection (SRS 2.2)**:
   - Plan as a staged capability: start with event flag + placeholder/manual review if dataset/model not ready; then integrate an action-recognition/violence model (e.g. trained on RWF-2000 / Real-Life Violence datasets noted in `notes/01-research.md`) as a secondary classifier on person crops/clips.
   - Keep interface pluggable so the rule pipeline can consume `VIOLENCE` events like others.
7. **Event publishing & persistence**:
   - On rule trigger, create incident payload with camera, type, time, confidence/count, zone, snapshot.
   - Save snapshot/clip to storage and insert `Incident` (and enqueue `Alert`) in Postgres via a trusted service interface (direct DB access from worker with a shared schema package, or an internal Django service/API — choose one and keep it consistent).
8. **Performance controls** (toward ≤2s alert latency, 24/7): frame sampling, batch/async inference, GPU utilization, per-camera FPS tuning, backpressure handling, process supervision (systemd/supervisor/Docker restart policies).

**Exit criteria:** Given test/RTSP streams, system detects people, draws/counts, and generates intrusion/crowd (and basic loitering) incidents reliably with stored evidence.

---

### Phase 5 — Real-time alerts and notifications (Week 5–6)
Implements REQ-10, REQ-11, REQ-13 and dashboard immediacy.

1. **Dashboard real-time channel**:
   - Add **Django Channels** WebSocket consumer (e.g. `/ws/alerts/`) authenticated per user/role.
   - Broadcast new incidents/alerts to connected authorized clients; support heartbeat/reconnect logic.
2. **Alert orchestration service**:
   - Central function: `create_alerts_for_incident(incident)` applies business rules (who to notify per severity/camera/role), dedupe/cooldown windows, and enqueues channel-specific delivery.
3. **Email notifications (REQ-10)**: configure Django email backend (SMTP); send templated emails with incident summary, time, camera, snapshot link.
4. **SMS notifications (REQ-11)**: integrate Twilio; send concise alerts to configured guard/CSO numbers; log provider SID/status/failures.
5. **Reliability & safety** (5.2): rate limiting, deduplication, per-camera cooldowns, and severity thresholds to avoid excessive/false alert floods; retry failed deliveries with limits.
6. **Incident lifecycle**: APIs/UI actions to acknowledge/resolve; propagate status updates to dashboard in real time.

**Exit criteria:** A triggered incident appears on dashboard in real time and (when enabled) sends email/SMS with correct logging and dedupe behavior.

---

### Phase 6 — Flutter dashboard and client app (Week 4–7, can overlap)
Implements REQ-12, REQ-13 and user-class workflows.

1. **App foundations**: auth flow (login, token storage/refresh, role-based navigation), API client layer, error/offline handling, environment-based config.
2. **Screens/modules**:
   - **Dashboard/Home**: system summary, active cameras, recent/open alerts, quick stats (today’s incidents, by type).
   - **Live monitoring (REQ-12)**: camera list/grid; live view per chosen strategy (embedded player/WebRTC/HLS/MJPEG or periodic annotated snapshots) with detection overlays/metadata where feasible.
   - **Alerts/notifications**: real-time alert list via WebSocket + pull-to-refresh REST fallback, alert details (type, camera, time, confidence, snapshot).
   - **Incidents/logs (REQ-13)**: searchable/filterable history (date range, camera, type, status), detail view, acknowledge/resolve actions (per role).
   - **Administration (CSO/System Admin)**: manage cameras, zones/thresholds, users/roles, notification settings (as permitted).
3. **Real-time UX**: WebSocket listener updates badge/count/feed; local notifications if targeting mobile guards (optional, FCM/APNs — future enhancement).
4. **Role-specific views**: guards see monitoring/alerts relevant to duty; admins see configuration; CSO sees overview/review.
5. **UI quality**: responsive layouts for desktop/web/tablet, clear severity cues, accessible basic controls.

**Exit criteria:** Authorized users can log in, view live monitoring, receive real-time alerts, and browse/manage incident history from Flutter.

---

### Phase 7 — Security, privacy, and compliance hardening (Week 7–8)
Addresses SRS 5.3, 5.5, and legal/ethical notes.

1. **Access control**: strict RBAC on every endpoint/consumer; no anonymous access to streams, snapshots, or incident data.
2. **Transport & secrets**: HTTPS/WSS in deployment, secure credential storage, rotated keys, least-privilege DB/service accounts.
3. **Data protection**: protect stored snapshots/clips and logs; define retention policy; restrict access by role/site.
4. **Privacy/ethics**: limit monitoring to approved areas only (per zone config), avoid collecting/inferring gender or personal attributes, post privacy notices per university policy.
5. **Audit logging**: admin actions, logins (as appropriate), incident status changes.

**Exit criteria:** Security checklist passed for authz, transport, secrets, and data-access boundaries.

---

### Phase 8 — Testing, performance tuning, and pilot (Week 8–9)
1. **Backend tests**: unit/integration tests for models, serializers, permissions, alert dedupe, incident creation APIs.
2. **AI/rule validation**: evaluate detection/rule accuracy on recorded clips; tune confidence thresholds, NMS, crowd/loiter parameters to reduce false positives (5.2).
3. **End-to-end tests**: simulate stream/event → incident stored → WebSocket alert → email/SMS (sandbox) → Flutter UI update.
4. **Performance & load**: measure per-camera FPS/latency, GPU/CPU/RAM usage, DB write load; verify alert latency target and multi-camera behavior (REQ-2).
5. **Resilience**: camera disconnect/reconnect, worker restart, DB/Redis outage handling, notification provider failures.
6. **Pilot deployment**: run in a controlled campus area/camera subset; collect feedback from guards/CSO and adjust thresholds/UI.

**Exit criteria:** MVP meets agreed accuracy/latency thresholds in pilot conditions with stable 24/7 run behavior.

---

### Phase 9 — Deployment and operations (Week 9–10)
1. **Packaging**: Dockerize Django (ASGI), Celery workers, AI workers, and supporting services; production `docker-compose` or Kubernetes manifests as needed.
2. **Production services**: Postgres with backups, Redis, reverse proxy (Nginx) for TLS termination and routing, media gateway if used.
3. **Hardware/GPU**: provision GPU-capable host for inference; size CPU/RAM/storage for streams, snapshots, and retention.
4. **Observability**: structured logging, health checks, metrics (camera FPS, inference time, queue lag, alert latency), and alerting for system failures.
5. **Runbooks**: installation/admin/user guides per SRS 2.6 (deployment steps, camera onboarding, threshold tuning, incident response workflow).
6. **Handover & maintenance plan**: model update process, dependency updates, backup/restore drills.

**Exit criteria:** Documented, reproducible deployment with monitoring, backups, and operator runbooks.

---

## 4. Requirement traceability (quick map)

| Requirement | Primary implementation |
|---|---|
| REQ-1, REQ-2 | `ai_engine` stream workers + camera registry/config |
| REQ-3, REQ-4 | YOLOv8 person detection + overlays/snapshots |
| REQ-5, REQ-6 | Tracking/counting + crowd threshold rules |
| REQ-7 | Zone dwell-time (loitering) tracking |
| REQ-8, REQ-9 | Restricted-zone geometry + intrusion events |
| REQ-10, REQ-11 | Django/Celery email + Twilio SMS alert channels |
| REQ-12, REQ-13 | Flutter live/log screens + Django incidents APIs/WebSockets |
| Auth/RBAC/Security | Django auth/permissions, secure transport, role-based Flutter UI |
| Logging/storage | Postgres incidents/alerts + snapshot/clip storage |

---

## 5. Key risks and decisions to settle early
- **Video to Flutter**: browser/app-compatible low-latency streaming is non-trivial; choose MJPEG/WebRTC/HLS/snapshot strategy based on target platforms and network.
- **Latency budget (≤2s)**: depends on model size, frame rate, network, and alert pipeline; measure early and tune.
- **Violence detection maturity**: requires appropriate labeled data/models and careful validation to control false positives/negatives (see datasets in `notes/01-research.md`).
- **Multi-camera scaling**: one process per stream is simple but resource-heavy; plan GPU scheduling and worker orchestration.
- **False alerts**: use temporal smoothing, confidence thresholds, cooldowns, and pilot tuning.
- **TBDs from SRS**: hardware, camera count, thresholds, deployment locations must be finalized before production sizing.

---

## 6. Suggested milestone summary
1. **M1 – Foundation**: repo, Django+Postgres, Flutter shell, auth/RBAC, core schema & APIs.
2. **M2 – AI MVP**: single/multi-camera ingest, YOLOv8 person detection, snapshots, basic incident logging.
3. **M3 – Rules & alerts**: crowd/intrusion/(basic loitering), WebSocket + email alerts, dashboard views.
4. **M4 – Full client & hardening**: complete Flutter workflows, SMS, security/privacy, testing & tuning.
5. **M5 – Pilot & deploy**: production deployment, monitoring, docs/runbooks, handover.
