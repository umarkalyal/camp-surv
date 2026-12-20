# 10 - RTSP Camera Inference Integration (Step 1 + Step 2)

## Scope
Step 1 (person detection) and Step 2 (violence classification) are integrated into the Django application as a camera inference worker/command.

This integration:
- reads an RTSP/camera stream,
- runs person detection and violence classification,
- can display a live preview,
- can create violence incidents/alerts in the application (with cooldown),
- updates camera heartbeat/status when run against a configured camera.

Rule-engine logic (crowd/intrusion/loitering, Feature 6 / Step 3) is not included.

## Application Components

### Service
- `backend/apps/detection/services/camera_stream.py`

Responsibilities:
- opens the stream with OpenCV (`cv2.VideoCapture`, FFmpeg backend)
- loads person model (`PERSON_MODEL_PATH`, default `backend/models/yolov8n.pt`)
- loads violence classifier (`VIOLENCE_MODEL_PATH`, default `ai/violence_yolov8_cls.pt`)
- runs person detection on sampled frames (`classes=[0]`)
- runs violence classification on a rolling frame window
- optionally creates a `VIOLENCE` incident and triggers alerts (`create_alerts_for_incident`)
- updates `Camera.status` / `Camera.last_heartbeat_at` when a camera record is used

### Management Command
- `backend/apps/detection/management/commands/run_camera_inference.py`

Run with a configured camera:
```bash
cd backend
python manage.py run_camera_inference --camera-id 1
```

Run directly with RTSP URL:
```bash
cd backend
python manage.py run_camera_inference --rtsp rtsp://192.168.1.17:554/
```

## Useful Options
```bash
python manage.py run_camera_inference \
  --camera-id 1 \
  --person-conf 0.40 \
  --person-every 3 \
  --violence-every 2.0 \
  --violence-window 16 \
  --violence-threshold 0.32 \
  --cooldown 30
```

- `--no-display` : run without OpenCV preview window
- `--no-incidents` : do not create incidents/alerts
- `--rtsp <url>` : override camera stream URL

## Data Flow
1. Command resolves source (`Camera.stream_url` or `--rtsp`).
2. Stream frames are read continuously.
3. Person detector runs on sampled frames and returns person boxes/count.
4. Violence classifier runs on a recent frame window and returns label/score.
5. If violence is detected (and camera + incidents enabled), a `VIOLENCE` incident is created (cooldown-protected) and alerts are generated via the existing alerts service.
6. Camera heartbeat/status is updated during processing.

## Notes
- Requires ML deps installed (`backend/requirements.txt`) and model files present.
- Default RTSP source can be passed as `--rtsp rtsp://192.168.1.17:554/`.
- This is a first application-level integration for live inference; production hardening (reconnect/backoff, worker supervision, multi-camera scheduling, rule engine) is the next step.
- See `notes/12-live-mjpeg-person-fight-integration.md` for the live MJPEG app view + worker frame publishing integration.
