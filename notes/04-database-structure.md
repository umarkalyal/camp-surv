# 04 - Database Structure (PostgreSQL / Django)

- created at: Sun Nov 22 09:03:34 PM PKT 2026
- based on: [`SRS-1.pdf`](../SRS-1.pdf), [`02-implementation-roadmap.md`](./02-implementation-roadmap.md), [`03-project-phases.md`](./03-project-phases.md)
- core stack: **Flutter**, **PostgreSQL**, **Django**

This document describes the proposed **PostgreSQL database structure** for the AI-Based Real-Time Smart Surveillance and Response System. The schema is designed for Django models/migrations, but the structure is documented as database tables for clarity.

---

## 1. Design goals

The database must support:
- **User & role management** (CSO, Security Guard, System Administrator) — SRS 2.3, 5.3, 5.5.
- **Camera & zone configuration** — REQ-1, REQ-2, REQ-7, REQ-8.
- **AI incidents/events and evidence** — REQ-3 to REQ-9, REQ-13, SRS 6.
- **Alerting and notification logs** — REQ-10, REQ-11, 5.2.
- **Auditability, retention, and operational monitoring** — 5.2, 5.3, 5.4.

### General conventions
- **Primary keys**: `bigserial`/`bigint` (Django default `BigAutoField`) or UUIDs if distributed generation is preferred. Examples below use `BIGINT` PKs for simplicity.
- **Timestamps**: all major tables include `created_at` and `updated_at` (`TIMESTAMPTZ`).
- **Soft delete**: optional `is_active` / `deleted_at` for configuration entities; avoid deleting incident/audit history.
- **JSONB**: used for flexible metadata (detection payloads, provider responses, bounding-box summaries) while keeping core query fields normalized.
- **Enums**: implement as Postgres enum types or Django `TextChoices` with `CHECK` constraints.

---

## 2. Entity relationship overview

```text
User/Role ----< UserRole >---- Role
User -------------------------< AuditLog
User -------------------------< Incident (acknowledged_by/resolved_by)

Camera -----------------------< Zone
Camera -----------------------< CameraHealthLog
Camera -----------------------< Incident
Zone -------------------------< Incident (nullable)

Incident ---------------------< IncidentMedia
Incident ---------------------< Alert
Alert ------------------------< NotificationDelivery

DetectionRule/Config (global or camera-scoped thresholds)
```

---

## 3. Core tables

## 3.1 `accounts_user`
Stores system users. Can be implemented as a Django custom user model.

| Column | Type | Constraints | Description |
|---|---|---|---|
| `id` | BIGINT | PK | User ID |
| `username` | VARCHAR(150) | UNIQUE, NOT NULL | Login username |
| `email` | VARCHAR(254) | UNIQUE, NULL/NOT NULL by policy | Email for login/alerts |
| `password_hash` | VARCHAR(255) | NOT NULL | Django password hash |
| `first_name` | VARCHAR(150) | NOT NULL DEFAULT '' | First name |
| `last_name` | VARCHAR(150) | NOT NULL DEFAULT '' | Last name |
| `phone_number` | VARCHAR(32) | NULL | For SMS alerts |
| `is_active` | BOOLEAN | NOT NULL DEFAULT TRUE | Can log in |
| `is_staff` | BOOLEAN | NOT NULL DEFAULT FALSE | Django admin access (limited) |
| `is_superuser` | BOOLEAN | NOT NULL DEFAULT FALSE | Full system admin/superuser |
| `last_login` | TIMESTAMPTZ | NULL | Last login time |
| `created_at` | TIMESTAMPTZ | NOT NULL DEFAULT now() | Created timestamp |
| `updated_at` | TIMESTAMPTZ | NOT NULL DEFAULT now() | Updated timestamp |

**Indexes**
- Unique: `username`, `email` (if enforced).
- Index: `is_active`.

---

## 3.2 `accounts_role` and `accounts_user_role`
Role-based access control (RBAC). If using Django Groups/Permissions only, this can be mapped to Django auth tables; a simple explicit role model is also fine for this project.

### `accounts_role`
| Column | Type | Constraints | Description |
|---|---|---|---|
| `id` | BIGINT | PK | Role ID |
| `code` | VARCHAR(50) | UNIQUE, NOT NULL | `CSO`, `SECURITY_GUARD`, `SYSTEM_ADMIN` |
| `name` | VARCHAR(100) | NOT NULL | Display name |
| `description` | TEXT | NULL | Role description |
| `created_at` | TIMESTAMPTZ | NOT NULL | Created |
| `updated_at` | TIMESTAMPTZ | NOT NULL | Updated |

### `accounts_user_role`
| Column | Type | Constraints | Description |
|---|---|---|---|
| `id` | BIGINT | PK | Row ID |
| `user_id` | BIGINT | FK -> `accounts_user.id`, NOT NULL | User |
| `role_id` | BIGINT | FK -> `accounts_role.id`, NOT NULL | Role |
| `assigned_at` | TIMESTAMPTZ | NOT NULL DEFAULT now() | Assignment time |
| `assigned_by_id` | BIGINT | FK -> `accounts_user.id`, NULL | Admin who assigned |

**Constraints/Indexes**
- Unique: (`user_id`, `role_id`).
- Index: `role_id`.

---

## 3.3 `cameras_camera`
Stores registered camera sources (REQ-1, REQ-2, SRS 6).

| Column | Type | Constraints | Description |
|---|---|---|---|
| `id` | BIGINT | PK | Camera ID |
| `name` | VARCHAR(150) | NOT NULL | Human-readable camera name |
| `code` | VARCHAR(64) | UNIQUE, NOT NULL | Stable camera identifier (e.g., `CAM-GATE-01`) |
| `location_name` | VARCHAR(255) | NOT NULL | Building/gate/area name |
| `description` | TEXT | NULL | Optional details |
| `stream_url` | TEXT | NOT NULL | RTSP/HTTP stream endpoint (store securely; consider encryption/secrets vault in production) |
| `stream_type` | VARCHAR(30) | NOT NULL | `RTSP`, `HTTP`, `FILE`, `WEBCAM` |
| `status` | VARCHAR(30) | NOT NULL DEFAULT 'INACTIVE' | `ACTIVE`, `INACTIVE`, `OFFLINE`, `ERROR` |
| `is_active` | BOOLEAN | NOT NULL DEFAULT TRUE | Config enabled |
| `fps_target` | INTEGER | NULL, CHECK > 0 | Optional processing FPS target |
| `resolution_width` | INTEGER | NULL | Optional expected/forced width |
| `resolution_height` | INTEGER | NULL | Optional expected/forced height |
| `last_heartbeat_at` | TIMESTAMPTZ | NULL | Last time worker saw frames |
| `created_by_id` | BIGINT | FK -> `accounts_user.id`, NULL | Creator |
| `created_at` | TIMESTAMPTZ | NOT NULL | Created |
| `updated_at` | TIMESTAMPTZ | NOT NULL | Updated |

**Indexes**
- Unique: `code`.
- Index: `status`, `is_active`, `location_name`.

---

## 3.4 `cameras_zone`
Defines monitored/restricted zones per camera (REQ-7, REQ-8, REQ-9).

| Column | Type | Constraints | Description |
|---|---|---|---|
| `id` | BIGINT | PK | Zone ID |
| `camera_id` | BIGINT | FK -> `cameras_camera.id`, NOT NULL | Owning camera |
| `name` | VARCHAR(150) | NOT NULL | Zone name |
| `zone_type` | VARCHAR(30) | NOT NULL | `RESTRICTED`, `MONITORING`, `LOITERING`, `CROWD` |
| `geometry` | JSONB | NOT NULL | Polygon points, e.g. `[{"x":0.1,"y":0.2}, ...]` normalized or pixel coords |
| `is_active` | BOOLEAN | NOT NULL DEFAULT TRUE | Zone enabled |
| `crowd_threshold` | INTEGER | NULL, CHECK > 0 | Optional per-zone crowd limit |
| `loiter_seconds` | INTEGER | NULL, CHECK > 0 | Optional per-zone loiter duration |
| `created_at` | TIMESTAMPTZ | NOT NULL | Created |
| `updated_at` | TIMESTAMPTZ | NOT NULL | Updated |

**Constraints/Indexes**
- Index: (`camera_id`, `is_active`).
- Index: `zone_type`.
- Optional check: geometry JSON shape validated at application layer.

---

## 3.5 `incidents_incident`
Primary event/incident log (REQ-3 to REQ-9, REQ-13, SRS 6).

| Column | Type | Constraints | Description |
|---|---|---|---|
| `id` | BIGINT | PK | Incident ID |
| `incident_uid` | UUID | UNIQUE, NOT NULL DEFAULT gen_random_uuid() | External/stable reference |
| `camera_id` | BIGINT | FK -> `cameras_camera.id`, NOT NULL | Source camera |
| `zone_id` | BIGINT | FK -> `cameras_zone.id`, NULL | Related zone, if any |
| `type` | VARCHAR(40) | NOT NULL | `PERSON_DETECTED`, `CROWD`, `LOITERING`, `INTRUSION`, `VIOLENCE`, `UNKNOWN` |
| `severity` | VARCHAR(20) | NOT NULL DEFAULT 'MEDIUM' | `LOW`, `MEDIUM`, `HIGH`, `CRITICAL` |
| `status` | VARCHAR(20) | NOT NULL DEFAULT 'OPEN' | `OPEN`, `ACKNOWLEDGED`, `RESOLVED`, `FALSE_POSITIVE` |
| `title` | VARCHAR(255) | NOT NULL | Short summary |
| `description` | TEXT | NULL | Detailed description |
| `occurred_at` | TIMESTAMPTZ | NOT NULL | Event timestamp from AI pipeline |
| `confidence` | NUMERIC(5,4) | NULL, CHECK 0-1 | Model confidence if applicable |
| `people_count` | INTEGER | NULL, CHECK >= 0 | For crowd/person-count events |
| `track_id` | VARCHAR(100) | NULL | Tracker ID for loitering/intrusion correlation |
| `metadata` | JSONB | NOT NULL DEFAULT '{}' | Bounding boxes, rule details, model version, raw payload summary |
| `acknowledged_by_id` | BIGINT | FK -> `accounts_user.id`, NULL | User who acknowledged |
| `acknowledged_at` | TIMESTAMPTZ | NULL | Acknowledge time |
| `resolved_by_id` | BIGINT | FK -> `accounts_user.id`, NULL | User who resolved |
| `resolved_at` | TIMESTAMPTZ | NULL | Resolve time |
| `resolution_note` | TEXT | NULL | Optional resolution note |
| `created_at` | TIMESTAMPTZ | NOT NULL | Record created |
| `updated_at` | TIMESTAMPTZ | NOT NULL | Record updated |

**Indexes**
- Index: `occurred_at DESC` (recent incidents).
- Index: (`camera_id`, `occurred_at DESC`).
- Index: (`type`, `status`, `occurred_at DESC`).
- Index: `severity`, `status`.
- GIN index (optional): `metadata` for advanced JSON queries.

---

## 3.6 `incidents_incident_media`
Stores evidence files associated with incidents (SRS 6, snapshots/clips).

| Column | Type | Constraints | Description |
|---|---|---|---|
| `id` | BIGINT | PK | Media ID |
| `incident_id` | BIGINT | FK -> `incidents_incident.id`, NOT NULL | Parent incident |
| `media_type` | VARCHAR(20) | NOT NULL | `SNAPSHOT`, `CLIP`, `ANNOTATED_SNAPSHOT` |
| `file_path` | TEXT | NOT NULL | Storage path/object key |
| `file_url` | TEXT | NULL | Resolved URL (if served via CDN/app) |
| `mime_type` | VARCHAR(100) | NULL | e.g. `image/jpeg`, `video/mp4` |
| `file_size_bytes` | BIGINT | NULL, CHECK >= 0 | Size |
| `captured_at` | TIMESTAMPTZ | NULL | Capture time |
| `metadata` | JSONB | NOT NULL DEFAULT '{}' | Frame no., bbox overlay info, etc. |
| `created_at` | TIMESTAMPTZ | NOT NULL | Created |

**Indexes**
- Index: (`incident_id`, `media_type`).
- Index: `captured_at`.

---

## 3.7 `alerts_alert`
Alert records generated from incidents for delivery and dashboard visibility.

| Column | Type | Constraints | Description |
|---|---|---|---|
| `id` | BIGINT | PK | Alert ID |
| `incident_id` | BIGINT | FK -> `incidents_incident.id`, NOT NULL | Source incident |
| `channel` | VARCHAR(20) | NOT NULL | `DASHBOARD`, `EMAIL`, `SMS` |
| `target_role` | VARCHAR(50) | NULL | Role target (`CSO`, `SECURITY_GUARD`, etc.) |
| `target_user_id` | BIGINT | FK -> `accounts_user.id`, NULL | Specific user target (optional) |
| `status` | VARCHAR(20) | NOT NULL DEFAULT 'PENDING' | `PENDING`, `SENT`, `FAILED`, `CANCELLED` |
| `priority` | VARCHAR(20) | NOT NULL DEFAULT 'NORMAL' | `LOW`, `NORMAL`, `HIGH` |
| `dedupe_key` | VARCHAR(255) | NULL | Prevent duplicate alerts in cooldown window |
| `payload` | JSONB | NOT NULL DEFAULT '{}' | Rendered message/payload snapshot |
| `scheduled_at` | TIMESTAMPTZ | NOT NULL DEFAULT now() | When to send/show |
| `sent_at` | TIMESTAMPTZ | NULL | Delivery time |
| `created_at` | TIMESTAMPTZ | NOT NULL | Created |
| `updated_at` | TIMESTAMPTZ | NOT NULL | Updated |

**Indexes**
- Index: (`incident_id`, `channel`).
- Index: (`status`, `scheduled_at`).
- Index: `dedupe_key`.
- Index: (`target_user_id`, `created_at DESC`).

---

## 3.8 `alerts_notification_delivery`
Detailed per-attempt delivery log for external notifications (email/SMS) and troubleshooting.

| Column | Type | Constraints | Description |
|---|---|---|---|
| `id` | BIGINT | PK | Delivery ID |
| `alert_id` | BIGINT | FK -> `alerts_alert.id`, NOT NULL | Related alert |
| `provider` | VARCHAR(50) | NOT NULL | `SMTP`, `TWILIO`, `WEBSOCKET`, etc. |
| `recipient` | VARCHAR(255) | NOT NULL | Email/phone/channel target |
| `attempt_no` | INTEGER | NOT NULL DEFAULT 1 | Retry attempt |
| `status` | VARCHAR(20) | NOT NULL | `SENT`, `FAILED`, `DELIVERED`, `UNKNOWN` |
| `provider_message_id` | VARCHAR(255) | NULL | Twilio SID / SMTP message-id etc. |
| `error_code` | VARCHAR(100) | NULL | Provider/system error code |
| `error_message` | TEXT | NULL | Error details |
| `response_payload` | JSONB | NOT NULL DEFAULT '{}' | Raw/sanitized provider response |
| `attempted_at` | TIMESTAMPTZ | NOT NULL DEFAULT now() | Attempt time |
| `created_at` | TIMESTAMPTZ | NOT NULL | Created |

**Indexes**
- Index: (`alert_id`, `attempted_at DESC`).
- Index: (`provider`, `status`).

---

## 4. Supporting/operational tables

## 4.1 `config_detection_setting`
Stores configurable detection thresholds (SRS 5.2, Appendix C TBDs).

| Column | Type | Constraints | Description |
|---|---|---|---|
| `id` | BIGINT | PK | Setting ID |
| `scope_type` | VARCHAR(20) | NOT NULL | `GLOBAL`, `CAMERA`, `ZONE` |
| `camera_id` | BIGINT | FK -> `cameras_camera.id`, NULL | Scope camera |
| `zone_id` | BIGINT | FK -> `cameras_zone.id`, NULL | Scope zone |
| `crowd_threshold` | INTEGER | NULL | Max people before alert |
| `loiter_seconds` | INTEGER | NULL | Dwell time threshold |
| `confidence_threshold` | NUMERIC(5,4) | NULL | Min detection confidence |
| `alert_cooldown_seconds` | INTEGER | NULL | Dedupe/cooldown window |
| `enabled_events` | JSONB | NOT NULL DEFAULT '[]' | Enabled event types |
| `is_active` | BOOLEAN | NOT NULL DEFAULT TRUE | Active config |
| `updated_by_id` | BIGINT | FK -> `accounts_user.id`, NULL | Last editor |
| `created_at` | TIMESTAMPTZ | NOT NULL | Created |
| `updated_at` | TIMESTAMPTZ | NOT NULL | Updated |

**Indexes**
- Index: (`scope_type`, `camera_id`, `zone_id`, `is_active`).

---

## 4.2 `monitoring_camera_health_log` (optional but recommended)
Tracks camera/worker health for 24/7 operations (SRS 5.1, 5.4).

| Column | Type | Constraints | Description |
|---|---|---|---|
| `id` | BIGINT | PK | Log ID |
| `camera_id` | BIGINT | FK -> `cameras_camera.id`, NOT NULL | Camera |
| `status` | VARCHAR(30) | NOT NULL | `ONLINE`, `OFFLINE`, `DEGRADED`, `ERROR` |
| `fps` | NUMERIC(6,2) | NULL | Observed FPS |
| `latency_ms` | INTEGER | NULL | Processing latency |
| `message` | TEXT | NULL | Error/status detail |
| `checked_at` | TIMESTAMPTZ | NOT NULL DEFAULT now() | Check time |

**Indexes**
- Index: (`camera_id`, `checked_at DESC`).

---

## 4.3 `audit_audit_log`
Records sensitive/admin actions (SRS 5.3, accountability).

| Column | Type | Constraints | Description |
|---|---|---|---|
| `id` | BIGINT | PK | Audit ID |
| `actor_user_id` | BIGINT | FK -> `accounts_user.id`, NULL | Who performed action |
| `action` | VARCHAR(100) | NOT NULL | e.g. `USER_CREATE`, `CAMERA_UPDATE`, `INCIDENT_RESOLVE` |
| `entity_type` | VARCHAR(100) | NOT NULL | Model/table name |
| `entity_id` | VARCHAR(100) | NULL | Affected record ID |
| `old_values` | JSONB | NULL | Before state (sanitized) |
| `new_values` | JSONB | NULL | After state (sanitized) |
| `ip_address` | INET | NULL | Request IP |
| `user_agent` | TEXT | NULL | Client info |
| `created_at` | TIMESTAMPTZ | NOT NULL DEFAULT now() | Event time |

**Indexes**
- Index: (`actor_user_id`, `created_at DESC`).
- Index: (`entity_type`, `entity_id`).
- Index: `action`.

---

## 5. Suggested enum values

| Enum/field | Values | Notes |
|---|---|---|
| `accounts_role.code` | `CSO`, `SECURITY_GUARD`, `SYSTEM_ADMIN` | SRS 2.3 |
| `cameras_camera.status` | `ACTIVE`, `INACTIVE`, `OFFLINE`, `ERROR` | Operational state |
| `cameras_zone.zone_type` | `RESTRICTED`, `MONITORING`, `LOITERING`, `CROWD` | Rule mapping |
| `incidents_incident.type` | `PERSON_DETECTED`, `CROWD`, `LOITERING`, `INTRUSION`, `VIOLENCE` | Extendable |
| `incidents_incident.severity` | `LOW`, `MEDIUM`, `HIGH`, `CRITICAL` | UI/alert priority |
| `incidents_incident.status` | `OPEN`, `ACKNOWLEDGED`, `RESOLVED`, `FALSE_POSITIVE` | Lifecycle |
| `alerts_alert.channel` | `DASHBOARD`, `EMAIL`, `SMS` | REQ-10/11 + dashboard |
| `alerts_alert.status` | `PENDING`, `SENT`, `FAILED`, `CANCELLED` | Delivery state |

---

## 6. Key relationships and integrity rules

1. **Camera → Zones**: one-to-many; deleting a camera should be restricted if incidents exist (prefer soft-disable with `is_active=false`).
2. **Camera/Zone → Incidents**: incidents keep historical FKs; use `ON DELETE RESTRICT` or `SET NULL` only where history semantics are clear (usually restrict for camera, set null for zone if zone removed).
3. **Incident → Media/Alerts**: one-to-many; cascade delete only in dev/test; in production preserve evidence or archive carefully.
4. **Alert → NotificationDelivery**: one-to-many delivery attempts.
5. **User references**: `acknowledged_by`, `resolved_by`, `created_by`, `updated_by` should be nullable with `SET NULL` on user removal to preserve records.

---

## 7. Performance and indexing notes

- Add composite indexes for the most common dashboard queries:
  - recent incidents: (`occurred_at DESC`)
  - camera incident feed: (`camera_id`, `occurred_at DESC`)
  - incident filters: (`type`, `status`, `occurred_at DESC`)
  - alert inbox: (`target_user_id`, `created_at DESC`) or role-based query path
- Partition `incidents_incident` and/or logs by time (monthly/quarterly) if event volume becomes high.
- Store large media in object storage/filesystem; keep only paths/URLs and metadata in Postgres.
- Consider table/row retention policies for health logs and raw delivery logs.

---

## 8. Security and privacy considerations

- **Do not store plaintext secrets** unnecessarily; RTSP credentials should be handled via secure config/secrets management.
- Restrict access to snapshot/clip URLs with authenticated, authorized endpoints.
- Avoid storing personal attributes unrelated to security operations (SRS legal/ethical requirement).
- Encrypt sensitive data at rest/in transit where deployment requires it (Postgres disk encryption, TLS, HTTPS/WSS).
- Maintain audit logs for admin/config/incident-status actions.

---

## 9. Django implementation mapping

| DB table | Suggested Django app/model |
|---|---|
| `accounts_user`, roles | `accounts.User`, `accounts.Role`, `accounts.UserRole` (or Django Groups) |
| `cameras_camera`, `cameras_zone` | `cameras.Camera`, `cameras.Zone` |
| `incidents_incident`, `incidents_incident_media` | `incidents.Incident`, `incidents.IncidentMedia` |
| `alerts_alert`, `alerts_notification_delivery` | `alerts.Alert`, `alerts.NotificationDelivery` |
| `config_detection_setting` | `monitoring.DetectionSetting` or `config.DetectionSetting` |
| `monitoring_camera_health_log` | `monitoring.CameraHealthLog` |
| `audit_audit_log` | `audit.AuditLog` or `accounts.AuditLog` |

> Final field names/types can be refined during implementation, but this structure covers the SRS requirements and the Flutter/Django/Postgres roadmap.
