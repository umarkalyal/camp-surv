# 14 - Final Demo Run Guide (Client Demo)

## What This Demo Shows
- One camera configured in the system
- Live camera feed in the main app interface (MJPEG)
- Live **person detection** (bounding boxes + count)
- Live **fight/violence detection** (label + score)
- Automatic **incident/alert logging** when violence is detected
- Model test pages (upload image/video for manual testing)

## Before You Start (Checklist)
- Camera is powered on and connected to the same network.
- You know the camera RTSP URL (example: `rtsp://192.168.1.17:554/`).
- Model files exist:
  - `backend\models\yolov8n.pt`
  - `ai\violence_yolov8_cls.pt`
- PostgreSQL is running and `backend\.env` is configured.
- Python venv + requirements are installed.

### Network / Camera Check Commands (when IP changes)
```powershell
ipconfig
```
**Purpose:** shows your Windows laptop IP address (Wi-Fi IPv4). Use it to confirm your network/subnet (e.g. `192.168.1.x`) and for `API_BASE` when needed.

```powershell
nmap -sn 192.168.1.0/24
```
**Purpose:** scans the local network to find connected devices and their IP addresses (use this to find the camera IP after network/Wi-Fi changes).

```powershell
ffprobe -rtsp_transport tcp -i rtsp://<CAMERA-IP>:554/
```
**Purpose:** tests the camera RTSP stream and confirms it is reachable (shows codec/resolution/FPS if working).

---

## Step 1 — Start Backend (Terminal 1)
```powershell
cd D:\fyp\camp-surv\backend
.\.venv\Scripts\Activate.ps1
python manage.py runserver 0.0.0.0:8000
```

Backend runs at: `http://localhost:8000`

---

## Step 2 — Start Live Detection Worker / Camera Inference (Terminal 2)
Run this after backend is running (separate terminal). This process reads the camera feed and runs person + fight/violence detection.

```powershell
cd D:\fyp\camp-surv\backend
.\.venv\Scripts\Activate.ps1
python manage.py run_camera_inference --camera-id 1 --no-display
```

Replace `1` with your camera ID.

Expected terminal output:
- `Stream opened: ...`
- model paths loaded
- periodic detection logs (FPS / persons / violence score)
- `Incident created...` when violence is detected (cooldown applied)

Keep this terminal running during demo.

---

## Step 3 — Start Frontend (Terminal 3)
Run frontend after backend and worker are running.

```powershell
cd D:\fyp\camp-surv\frontend
flutter pub get
flutter run -d chrome --dart-define=API_BASE=http://localhost:8000
```

Open the app in Chrome (Flutter will open it).

---

## Step 3 — Login / Admin Setup (One-time)
- Login with your admin user.
- If you cannot add a camera, make sure the user has `SYSTEM_ADMIN` role.
- Role can be assigned via Django shell (one-time):

```powershell
cd D:\fyp\camp-surv\backend
.\.venv\Scripts\Activate.ps1
python manage.py shell
```

```python
from apps.accounts.models import User, Role, UserRole
user = User.objects.get(username="YOUR_USERNAME")
role, _ = Role.objects.get_or_create(code="SYSTEM_ADMIN", defaults={"name": "System Administrator"})
UserRole.objects.get_or_create(user=user, role=role)
print(user.username, user.role_codes)
exit()
```

Then log out and log in again.

---

## Step 4 — Add One Camera (One-time / When IP changes)
In the app:
1. Go to **Camera Setup / Camera Management**
2. Click **Add Camera**
3. Enter:
   - Name (e.g. `Main Gate Camera`)
   - Code (e.g. `CAM-01`)
   - Location (e.g. `Main Gate`)
   - Stream URL: `rtsp://<CAMERA-IP>:554/`
   - Stream type: `RTSP`
   - Status: `ACTIVE`
4. Save

Find camera ID (if needed):
```sql
SELECT id, code, name, stream_url FROM cameras_camera;
```

---

---

## Step 6 — Show the Client (Demo Flow)

### A. Main Live View
- Open **Home** page.
- Show the single camera live feed.
- Point out:
  - live camera stream
  - person bounding boxes
  - person count
  - violence label/score

### B. Fight/Violence Detection
- When a fight/violent activity appears in camera view, the worker detects it.
- Show terminal log (`Violence` / score / incident created).
- Then open **Alerts** / **Logging (Incidents)** page to show generated records.

### C. Manual Model Tests (Optional)
- Open **Model Tests** page.
- Upload a video/image to:
  - Person Detection Test
  - Violence Predictor
  - Fight Detection Test

This is useful if live camera activity is not available during demo.

---

## Recommended Demo Order (Simple)
1. Start backend (Python app)
2. Start detection worker / camera inference (after backend is running)
3. Start frontend (Flutter)
4. Open Home (live feed + detections)
5. Show Alerts/Incidents logging
6. Show Model Tests page (backup demo)

## Important Notes
- Run the **worker in a separate terminal** while backend/frontend are running.
- If camera feed shows but no boxes, make sure worker is running and then refresh Home.
- iCam365 may allow limited RTSP connections. Avoid opening VLC + worker + extra streams at the same time.
- If network changes, update camera RTSP IP in Camera Management (and restart worker).

## Quick Troubleshooting
- **No live feed**: test RTSP in VLC, check camera URL, restart backend.
- **Feed but no detections**: worker not running / wrong camera ID / model missing.
- **Model not found**: ensure `yolov8n.pt` and `violence_yolov8_cls.pt` are in correct folders.
- **DB/API errors**: PostgreSQL not running or `.env` DB values incorrect.

## Stop After Demo
- Stop frontend: `Ctrl+C` (Terminal 3)
- Stop worker: `Ctrl+C` (Terminal 2)
- Stop backend: `Ctrl+C` (Terminal 1)
