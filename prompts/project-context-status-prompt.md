# Campus Sentinel — Project Context & Current Status

## What We Wanted to Build
Campus Sentinel is an AI-powered smart campus surveillance system for a university environment. The planned product is a web/mobile application (Flutter frontend + Django/DRF backend + PostgreSQL) that helps campus security monitor cameras, detect security-related events, and manage incidents.

### Core Features (Planned)
1. **Authentication & Roles** — Register/login (JWT), profile, password reset, role-based access (`CSO`, `SECURITY_GUARD`, `SYSTEM_ADMIN`).
2. **Camera Management** — CRUD for cameras (name, location, stream URL, status), role-protected management.
3. **Live Monitoring Dashboard** — Camera status summary and live/preview monitoring view.
4. **Person Detection** — Detect people in camera/video frames using a pretrained YOLO model (COCO person class), used for monitoring and rule triggers.
5. **Fight/Violence Detection** — Detect fight/violence from camera/video input using an AI model and surface results in the system.
6. **Rule-Based Security Events** — Evaluate detections against configured zones/rules (restricted-area intrusion, crowd threshold, loitering) and generate incidents.
7. **Alerts & Notifications** — Create alerts when incidents occur (dashboard/email; SMS/real-time push as enhancements).
8. **Incident Logging & Evidence** — Store incidents with type, time, camera, confidence, status workflow, and evidence (snapshots/clips).
9. **Admin/Config & Audit** — Manage users/roles, zones, detection settings, and audit logs.

### AI/Model Goal
- Use a pretrained YOLOv8 model for person detection (no custom training needed).
- Train/use a violence/fight detection model for campus surveillance scenarios.
- Feed model outputs into a rule engine to generate incidents and alerts automatically.

## Dataset / Labeling Issue
For violence detection, we worked with the Real Life Violence Situations dataset (Kaggle: `mohamedmustafa/real-life-violence-situations-dataset`, ~2000 videos: Violence / NonViolence). A key issue was that the videos were not labeled for object detection:

- The dataset provides **video-level labels only** (`Violence` / `NonViolence`).
- There are **no bounding-box annotations** (no frame-level person/fight localization labels).
- Because the videos were not labeled with boxes, we could not train a YOLO detection model that outputs fight/violence bounding boxes directly from this dataset.

### How We Handled It
- We trained a **YOLOv8 classification model** (`yolov8m-cls`) instead of a detection model.
- Approach: sample 16 frames per video, train on extracted frames (video label inherited by sampled frames), then average per-frame violence probabilities for a video-level prediction.
- Video-level split was used (train/val/test by video, not frame) to avoid leakage; exact duplicates were removed.
- Exported model: `ai/violence_yolov8_cls.pt`
- Config/result: `ai/violence_config.json` (threshold `0.32`, image size `224`, 16 frames, test accuracy `97.65%`, AUC `0.9975`).

### Impact of the Labeling Issue
- The trained model is a **classifier** (returns violence probability/label), not a detector (no bounding boxes).
- The existing generic fight-detection backend endpoint was designed around YOLO detection-style box outputs, so this classifier cannot be dropped into that path without an adapter/ dedicated endpoint.
- For true fight localization (bounding boxes), a properly box-labeled dataset and detection-model training would be required.

## Current Status of the Project

### Implemented (Working / MVP)
- **Feature 1 (Auth + Roles):** Done. Register/login/JWT/me/password reset, RBAC roles.
- **Feature 2 (Camera Management):** Done. Camera CRUD, filters, RBAC, Flutter UI.
- **Feature 3 (Live Monitoring):** Done (MVP). Summary + camera grid/detail/preview; full RTSP embedding needs a media gateway.
- **Feature 7 (Alerts & Notifications):** Done (MVP). Alert records, incident-triggered alerts, email attempt, SMS placeholder, Flutter alerts page. No WebSocket push/Twilio yet.
- **Feature 8 (Incident Logging & Evidence):** Done. Incident create/list/detail/acknowledge/resolve + snapshot/clip upload.
- **Feature 9 (Admin/Config & Audit):** Done (MVP). User/role admin APIs, zones/settings config, audit logs, Flutter admin page.

### Partially Implemented
- **Feature 5 (Fight/Violence Detection):** Partial.
  - Upload/test endpoint and Flutter test page exist (`/api/detection/fight/`, fight detection UI).
  - Model is pluggable (`.pt`) but the trained violence classifier is classification-based (`probs`), while the old fight endpoint expects detection boxes.
  - No live camera stream inference pipeline and no automatic incident creation from live detection.
- **Feature 6 (Rule-Based Security Events):** Partial (foundation only).
  - Zone and DetectionSetting models/APIs exist.
  - Rule engine logic (crowd/intrusion/loitering evaluation, dedupe/cooldown, automatic event generation) is not implemented.

### Not Implemented
- **Feature 4 (Person Detection):** Not implemented as an integrated feature/pipeline. Pretrained `yolov8n.pt` can be used (no training required), but the person-detection flow is not completed as a working end-to-end feature.

### Recent Progress (Violence Classifier Integration)
- Added a dedicated violence classification backend service/endpoint for the trained model:
  - `POST /api/detection/violence/`
  - Uses `ai/violence_yolov8_cls.pt` (YOLOv8 classification)
  - Supports image/video upload, samples frames for video, returns label, violence score, threshold, and per-frame scores.
- Added a Flutter "Violence Predictor" page/card (`/detect/violence`) to upload media and run the trained model.
- Merged Python dependencies into `backend/requirements.txt` (includes CPU-only PyTorch setup, `ultralytics`, `opencv-python-headless`, `numpy`; no NVIDIA packages).

### Overall Summary
- Core platform features (auth, cameras, monitoring MVP, incidents/evidence, alerts MVP, admin/audit) are in place.
- AI work produced a working violence **classification** model, but the original dataset labeling limitation (video-level labels, no bounding boxes) means detection/localization remains constrained.
- Remaining practical work: complete person detection (Feature 4), complete fight/violence integration for the real use case (Feature 5), implement rule engine (Feature 6), and harden real-time alerts (WebSocket/SMS).
