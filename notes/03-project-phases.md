# 03 - Project Phases (6-Phase Plan)

- created at: Sun Nov 22 09:03:34 PM PKT 2026
- based on: [`SRS-1.pdf`](../SRS-1.pdf) and [`02-implementation-roadmap.md`](./02-implementation-roadmap.md)
- core stack: **Flutter**, **PostgreSQL**, **Django**

This document divides the project into **6 execution phases**. Each phase has a goal, scope, key tasks, deliverables, dependencies, and exit criteria.

---

## Phase 1 — Foundation, Planning, and Environment Setup

### Goal
Establish a clear scope, architecture, and development environment so all team members can build consistently.

### Scope
- SRS review and requirement baseline (REQ-1–REQ-13, NFRs).
- Resolve/prioritize TBDs from SRS Appendix C (camera count/types, GPU, thresholds, deployment locations).
- Architecture and project structure decisions.
- Local/dev infrastructure bootstrap.

### Key tasks
1. **Requirement analysis**
   - Map SRS features to MVP vs. full release.
   - Define user roles and permissions: CSO, Security Guard, System Administrator.
   - Finalize initial detection rules (crowd threshold, loitering duration, restricted zones policy).
2. **Architecture design**
   - Create system architecture, use-case, sequence, and ERD diagrams.
   - Decide video delivery strategy for Flutter (MJPEG/WebRTC/HLS/snapshot-based) and document tradeoffs.
   - Define service boundaries: Django API, AI inference workers, Flutter client, Postgres DB.
3. **Repository and tooling setup**
   - Create repo layout: `backend/`, `ai_engine/`, `mobile/`, `infra/`, `docs/`, `notes/`.
   - Initialize Django project/apps (`accounts`, `cameras`, `monitoring`, `incidents`, `alerts`).
   - Initialize Flutter app with state management, routing, and API client structure.
4. **Infrastructure setup**
   - Configure PostgreSQL (local/Docker), Redis (for Channels/Celery later), and `.env` templates.
   - Add linting/formatting/testing scaffolding (e.g., Ruff/Black/pytest for Django, Flutter analyze/test).
   - Set up basic CI checks (optional but recommended).

### Deliverables
- Approved MVP scope and architecture diagrams.
- Running local skeletons: Django server, Postgres, Flutter app.
- Initial backlog/issues mapped to SRS requirements.

### Dependencies
- Access to SRS, stakeholders/supervisor for TBD decisions.

### Exit criteria
- Team can run the project locally.
- Architecture and MVP boundaries are documented and agreed upon.

---

## Phase 2 — Database, Authentication, and Core Backend APIs

### Goal
Build the secure backend foundation: data model, role-based access, and core REST APIs.

### Scope
- PostgreSQL schema and Django models/migrations.
- Authentication and RBAC.
- CRUD APIs for core entities.
- API documentation.

### Key tasks
1. **Database implementation** (see `04-database-structure.md`)
   - Implement models for users/roles, cameras, zones, incidents, alerts/notifications, media, and audit/config.
   - Add indexes, constraints, foreign keys, and enum/status fields.
   - Run and verify migrations in Postgres.
2. **Authentication & authorization**
   - Implement JWT/token auth (login, refresh, logout/profile).
   - Enforce RBAC permissions per endpoint and action.
   - Add secure password handling and user management flows for System Admin.
3. **Core Django REST APIs**
   - `/api/auth/*` — authentication/profile.
   - `/api/cameras/`, `/api/zones/` — camera/zone registry and configuration.
   - `/api/incidents/`, `/api/alerts/` — listing, filtering, detail, acknowledge/resolve.
   - `/api/dashboard/summary/` — high-level metrics for UI.
   - `/api/config/` or threshold endpoints — configurable detection settings.
4. **Validation and documentation**
   - Serializer validation for inputs (zone geometry, thresholds, RTSP URLs, etc.).
   - Pagination/filtering/sorting for logs.
   - OpenAPI/Swagger documentation (e.g., drf-spectacular).

### Deliverables
- Postgres schema/migrations and seeded dev data.
- Secure, documented REST APIs.
- Role-based access control enforced.

### Dependencies
- Phase 1 architecture and environment setup.

### Exit criteria
- Authenticated users can access only permitted endpoints.
- Core entities can be created/read/updated through APIs with proper validation.

---

## Phase 3 — AI Video Ingestion and Detection Engine

### Goal
Implement the real-time video processing and AI detection pipeline that generates security events.

### Scope
- Camera stream ingestion.
- YOLOv8 person detection and tracking.
- Rule-based crowd, intrusion, and loitering detection.
- Violence detection integration plan/implementation.
- Incident evidence capture (snapshots/clips metadata).

### Key tasks
1. **AI engine setup**
   - Set up `ai_engine/` Python environment with OpenCV, PyTorch, Ultralytics YOLOv8.
   - Verify CPU/GPU runtime; select model size based on hardware (e.g., YOLOv8n/s/m).
2. **Camera ingestion (REQ-1, REQ-2)**
   - Read RTSP/HTTP streams via OpenCV/FFmpeg.
   - Support multiple cameras with worker processes/threads and reconnect/backoff.
   - Track camera health/status (online/offline, last frame time).
3. **Detection and tracking (REQ-3, REQ-4, REQ-5)**
   - Run person detection on frames/sampled frames.
   - Add multi-object tracking (e.g., ByteTrack/BoT-SORT) for stable IDs.
   - Generate bounding box overlays and snapshot evidence.
4. **Rule evaluation (REQ-6, REQ-7, REQ-8, REQ-9)**
   - **Crowd**: count people in frame/zone; trigger alert when threshold exceeded for configured duration/window.
   - **Intrusion**: detect tracked person entering configured restricted zone polygon.
   - **Loitering**: measure dwell time per tracked ID in a zone; trigger on duration threshold.
   - Apply temporal smoothing/debounce to reduce false positives.
5. **Violence detection (SRS 2.2)**
   - Define pluggable event interface for `VIOLENCE`.
   - MVP: start with placeholder/manual review workflow or lightweight classifier; full: train/integrate action-recognition model using datasets noted in `01-research.md` (RWF-2000 / Real-Life Violence Situations).
6. **Incident generation**
   - On rule trigger, create incident payload with type, camera, zone, confidence/count, timestamp, and snapshot path.
   - Persist via Django service/internal API/DB integration pattern chosen in Phase 1.

### Deliverables
- Working AI worker(s) capable of processing camera streams.
- Detection events for person/crowd/intrusion/loitering (and violence path defined/integrated as planned).
- Stored incident evidence (snapshots/metadata).

### Dependencies
- Phase 2 database/models and camera/zone configuration APIs.

### Exit criteria
- System can process test/live camera feeds and generate valid incidents with acceptable latency and evidence.

---

## Phase 4 — Alerts, Notifications, and Real-Time Communication

### Goal
Deliver timely, reliable alerts to security users through dashboard and external channels.

### Scope
- Real-time dashboard updates.
- Alert creation, deduplication, and lifecycle.
- Email and SMS notifications.
- Incident acknowledgement/resolution workflow.

### Key tasks
1. **Real-time infrastructure**
   - Add Django Channels/ASGI (Daphne/Uvicorn) and Redis channel layer.
   - Implement authenticated WebSocket endpoint for alert/event push.
2. **Alert orchestration (REQ-10, REQ-11)**
   - Create alert records from incidents based on severity, type, camera, and role rules.
   - Implement dedupe/cooldown windows to avoid alert storms (SRS 5.2).
   - Add delivery status tracking (`pending/sent/failed`, provider response).
3. **Notification channels**
   - **Dashboard/In-app**: WebSocket push + REST fallback.
   - **Email**: SMTP configuration and templated incident emails.
   - **SMS**: Twilio integration for concise alerts (sandbox first, then production config).
4. **Incident lifecycle**
   - Endpoints/actions for acknowledge, resolve, and notes (as needed).
   - Audit who changed status and when.
5. **Reliability**
   - Retry strategy for transient notification failures.
   - Logging/monitoring for alert latency and delivery success rate.

### Deliverables
- Real-time alert pipeline from AI incident to dashboard/notifications.
- Alert history and delivery logs.
- Dedupe/throttling controls.

### Dependencies
- Phase 3 incident generation.
- Phase 2 user/contact/role data.

### Exit criteria
- A triggered incident creates alerts visible in real time and, when configured, delivered via email/SMS within target latency.

---

## Phase 5 — Flutter Dashboard and Client Application

### Goal
Provide an intuitive, role-based client for monitoring, alert response, and administration.

### Scope
- Flutter app for CSO, Security Guard, and System Administrator.
- Live monitoring, alerts, incident logs, and admin/config screens.
- Secure API/WebSocket integration.

### Key tasks
1. **App foundation**
   - Implement auth flow, secure token storage, refresh handling, and role-based navigation.
   - Build API client/service layer and error handling.
2. **Core screens (REQ-12, REQ-13)**
   - **Login/Profile**: authentication and role-aware entry.
   - **Dashboard**: summary cards, active cameras, recent incidents/alerts.
   - **Live Monitoring**: camera list/grid and selected camera view using chosen stream strategy.
   - **Alerts**: real-time feed, detail view, severity/status indicators.
   - **Incidents/Logs**: filters (date/camera/type/status), detail, evidence snapshot, acknowledge/resolve.
3. **Administration screens**
   - Camera and zone management (admin/authorized roles).
   - User/role management (System Admin).
   - Threshold/notification configuration views (authorized roles).
4. **Real-time UX**
   - WebSocket subscription for incoming alerts; fallback polling if disconnected.
   - Visual/audible cues for high-severity alerts (platform-appropriate).
5. **Usability and polish**
   - Responsive layouts for desktop/web/tablet.
   - Clear loading/empty/error states; accessibility basics.

### Deliverables
- Functional Flutter application integrated with Django/Postgres backend.
- Role-based workflows for monitoring, response, and administration.

### Dependencies
- Phase 2 APIs and auth.
- Phase 4 real-time/alert endpoints.

### Exit criteria
- End users can log in, monitor cameras, receive alerts, review incidents, and perform role-allowed management actions.

---

## Phase 6 — Testing, Security, Deployment, and Handover

### Goal
Validate the system against SRS quality requirements and prepare it for pilot/production use.

### Scope
- Functional, integration, performance, and security testing.
- Hardening for privacy and 24/7 operation.
- Deployment, monitoring, documentation, and handover.

### Key tasks
1. **Testing & QA**
   - Unit/integration tests for Django APIs, permissions, alert logic, and DB operations.
   - Flutter widget/integration tests for critical flows.
   - End-to-end tests: stream/event → incident → alert → notification → UI update.
   - AI validation on recorded datasets/clips; tune thresholds to reduce false alerts.
2. **Performance & reliability (SRS 5.1, 5.2, 5.4)**
   - Measure inference FPS, end-to-end alert latency (target ≤ 2s), and multi-camera load.
   - Add process supervision/restart policies, health checks, and failure recovery.
   - Verify data integrity for incidents/snapshots and 24/7 run stability.
3. **Security & privacy (SRS 5.3, 5.5, legal/ethical)**
   - Enforce HTTPS/WSS, secure secrets, least-privilege DB/service accounts.
   - Audit logging for sensitive/admin actions.
   - Ensure monitoring is limited to approved zones and avoid personal-attribute profiling.
   - Define retention/backup policy for snapshots and logs.
4. **Deployment & operations**
   - Containerize services (Django/ASGI, Celery, AI workers, Redis, Postgres, media gateway as needed).
   - Configure production reverse proxy, TLS, backups, and environment variables.
   - Set up observability: logs, metrics, and alerts for system health.
5. **Documentation & handover**
   - Installation guide, admin guide, user manual, and runbooks (SRS 2.6).
   - Finalize TBDs and record known limitations/future improvements.

### Deliverables
- Tested and hardened release candidate/pilot build.
- Deployment scripts/configuration and operational runbooks.
- Final project documentation and handover package.

### Dependencies
- All previous phases feature-complete for MVP scope.

### Exit criteria
- MVP passes agreed functional/security/performance checks.
- System is deployable, documented, and ready for pilot or production rollout.
