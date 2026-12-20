# Live RTSP Camera in App — Problem & Research Notes

## Problem / Question
We want to change the application workflow so that:
- only one camera is added (primary camera),
- that camera is shown live in the main interface,
- the app offers three main functionalities: **Intrusion Detection**, **Fight Detection**, and **Logging**.

Questions:
1. Can we show the live RTSP stream inside the app?
2. Can the intrusion detection feature also work on the live camera feed?
3. What would be required to run the camera live end-to-end?

## Context (Current State)
- Camera used: iCam365 (Wi-Fi camera).
- RTSP stream is working and tested:
  - Camera IP (example): `192.168.1.17`
  - RTSP URL: `rtsp://192.168.1.17:554/`
  - Verified via FFprobe and VLC (H.265/HEVC, 1920x1080, ~12 FPS).
- Python/OpenCV frame capture works (`scripts/test_rtsp_stream.py`).
- A backend inference worker exists (`python manage.py run_camera_inference --camera-id <id>`) that can:
  - read RTSP frames,
  - run person detection (`yolov8n.pt`),
  - run violence classification (`violence_yolov8_cls.pt`),
  - create incidents/alerts (basic violence flow).
- Current Flutter app pages are mostly upload-based test pages for detection; Live Monitoring is MVP and RTSP does not play directly in the app.

## Answer / Guidance

### 1) Can we show live RTSP stream inside the app?
**Not directly/reliably with raw RTSP** in Flutter web/browser. Browsers do not natively play `rtsp://` streams.

**Yes, if we convert/restream it** using a gateway or backend stream endpoint. Common options:

| Option | How it works | Pros | Cons | Fit for MVP |
|---|---|---|---|---|
| MJPEG over HTTP | Backend reads RTSP frames (OpenCV/FFmpeg), encodes JPEGs, serves `multipart/x-mixed-replace` stream | Simplest to implement, easy to show in Flutter/Web as image stream | Higher bandwidth, no audio, not as efficient | **Best/simple MVP** |
| HLS (`.m3u8`) | FFmpeg/MediaMTX converts RTSP to HLS segments | Browser-friendly, stable playback | More setup, higher latency | Good for viewing |
| WebRTC | Media gateway converts RTSP to WebRTC | Low latency, real-time | Most complex setup/signaling | Advanced |

**Recommendation:** use **MJPEG** for quick in-app live preview, or HLS if smoother playback is needed.

### 2) Can intrusion detection work on live camera feed?
**Yes.** Intrusion detection can run on the same live RTSP feed.

Typical flow:
1. Read live frame from RTSP.
2. Run person detection (YOLO, person class).
3. Check detected person position (bbox centroid/foot point) against configured restricted zone polygon.
4. If rule matches (person inside restricted zone), create an `INTRUSION` incident/alert.
5. Apply cooldown/dedupe to avoid alert spam.

This requires the **rule engine (Feature 6)** logic (zones + point-in-polygon + cooldown), not just the person detection model.

### 3) What is required to run the camera live end-to-end?

#### A. Camera / Network
- Camera powered on and reachable on local network.
- Stable RTSP URL (e.g. `rtsp://192.168.1.17:554/`).
- Prefer DHCP reservation so camera IP does not change.

#### B. Live Stream Ingestion Worker
- A backend worker/process (separate from Django web server) that:
  - connects to RTSP,
  - reads frames continuously,
  - reconnects on stream failure,
  - samples frames for performance (e.g. every Nth frame).

#### C. AI Inference
- Person detection model: `backend/models/yolov8n.pt`
- Violence/fight classification model: `ai/violence_yolov8_cls.pt`
- CPU/GPU resources sufficient for near-real-time processing.

#### D. Rule Engine (for intrusion)
- Camera zone configuration (restricted area polygon).
- Detection settings (thresholds, cooldown).
- Logic for:
  - person-in-zone (intrusion),
  - crowd threshold,
  - loitering duration (optional later),
  - dedupe/cooldown.

#### E. Application Integration
- Create incidents/alerts in DB (`Incident`, `Alert`).
- Expose live status/results to frontend (API/WebSocket).
- Show logs in Incidents/Alerts pages.

#### F. In-App Live Viewing (for main interface)
- RTSP-to-browser-compatible stream (MJPEG/HLS/WebRTC).
- Backend endpoint for stream (example: `/api/cameras/<id>/live.mjpg`).
- Frontend widget/page to display the stream and detection overlays/status.

#### G. Operational Setup
- FFmpeg + OpenCV installed.
- ML dependencies installed (CPU-only PyTorch + ultralytics + numpy + opencv).
- Run web backend and inference worker separately.

## Suggested MVP Implementation (Simple)
1. Keep one primary camera configured in DB/UI.
2. Add backend MJPEG endpoint that reads RTSP and overlays detections.
3. Show that MJPEG stream on the main app screen.
4. Run live person + violence inference on the same stream/worker.
5. Add simple restricted-zone intrusion rule (person inside polygon => INTRUSION incident).
6. Keep Fight Detection and Logging as main actions; move model-test upload cards to a secondary "Model Tests" page.

## Key Research Topics
- RTSP to MJPEG in Python/OpenCV (`multipart/x-mixed-replace`)
- RTSP to HLS/WebRTC using MediaMTX/FFmpeg
- Flutter displaying MJPEG/live streams
- YOLO person tracking + zone intrusion detection
- Cooldown/deduplication for alert generation
