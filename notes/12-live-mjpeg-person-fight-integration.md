# 12 - Live MJPEG View + Person/Fight Detection Integration

## Summary
This update integrates live camera viewing in the app and connects person + fight/violence detection to the live stream.

Included now:
- MJPEG live camera view in the main app interface
- Model test cards moved to a separate page
- Person detection on live stream
- Fight/violence detection on live stream
- Annotated live feed (person boxes + violence label/score)
- Violence incident/alert creation from live detections (cooldown)

Not included yet:
- Intrusion detection zone/rule engine (restricted zone polygon, cooldown/dedupe rules)

## Frontend Changes

### Main Screen (Home)
- `frontend/lib/features/home/home_page.dart`
- Shows the primary configured camera (first camera) as the main focus.
- Displays live MJPEG stream from backend.
- Main actions now include: Logging, Model Tests, Alerts.
- Camera setup button links to camera management.

### MJPEG Web Rendering Fix
- `frontend/lib/features/home/mjpeg_view.dart`
- `frontend/lib/features/home/mjpeg_view_web.dart`
- `frontend/lib/features/home/mjpeg_view_io.dart`

Reason: browser URL worked but Flutter web `Image.network` did not render the continuous MJPEG stream reliably. Web now uses a native `<img>` element via `HtmlElementView`.

### Model Tests Moved
- New page: `frontend/lib/features/detection/model_tests_page.dart` (`/model-tests`)
- Route added in `frontend/lib/core/router.dart`
- Moved test cards off Home:
  - Person Detection Test
  - Fight Detection Test
  - Violence Predictor

## Backend Changes

### MJPEG Live Endpoint
- `backend/apps/cameras/views.py` -> `camera_live_mjpg`
- `backend/config/urls.py` -> `GET /api/cameras/<int:pk>/live.mjpg`

Behavior:
- If a live inference worker is publishing frames for the camera, serve those frames (includes detection overlays).
- If no worker frames are available, fall back to reading the camera stream directly (raw live view).

### Shared Frame Store
- `backend/apps/detection/services/frame_store.py`

Purpose:
- Worker writes latest annotated JPEG frame to disk (`/tmp/campus_sentinel/camera_<id>.jpg` by default).
- MJPEG endpoint reads and serves that frame.
- Avoids opening a second RTSP connection when worker is already running.

### Live Inference Worker Integration
- `backend/apps/detection/services/camera_stream.py`
- `backend/apps/detection/management/commands/run_camera_inference.py`

Worker now:
- reads RTSP/camera stream
- runs person detection (`backend/models/yolov8n.pt`, sampled frames)
- runs violence classification (`ai/violence_yolov8_cls.pt`, rolling frame window)
- overlays detections on the frame
- publishes latest frame for MJPEG endpoint
- creates `VIOLENCE` incidents and triggers alerts (cooldown) when enabled
- updates camera heartbeat/status

## How to Run (Live App Integration)

1. Start backend:
```bash
cd backend
source .venv/bin/activate
python manage.py runserver
```

2. Start worker (separate terminal):
```bash
cd backend
source .venv/bin/activate
python manage.py run_camera_inference --camera-id 1 --no-display
```

3. Start frontend and open Home (`/home`):
- Home shows live camera feed.
- If worker is running, feed includes person boxes and violence label/score.
- Violence detections create incidents/alerts (visible in app).

## Notes
- Single-camera RTSP devices may reject extra connections; worker + MJPEG frame sharing avoids double RTSP reads.
- Current MJPEG endpoint is simple (no Redis). Redis worker architecture can be added later if needed.
- Intrusion detection (zone/rule engine) is pending.
