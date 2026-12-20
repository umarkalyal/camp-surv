# 13 - Windows Setup & Network Change Guide

## 1) When Moving to a New Windows Device

### A. Install prerequisites
- **Python 3.10+** (add to PATH)
- **Git** (optional, if cloning)
- **PostgreSQL** (if using same DB setup)
- **Flutter SDK** (for frontend)
- **FFmpeg** (recommended; needed for RTSP/OpenCV workflows)
- **VLC** (optional, useful to test RTSP camera URL)

### B. Copy the project
Copy the project folder to the Windows laptop (example: `D:\fyp\camp-surv\`).

Make sure these model files exist (they may be gitignored):
- `backend\models\yolov8n.pt`
- `ai\violence_yolov8_cls.pt`

If missing, copy them manually into those exact locations.

### C. Backend setup (PowerShell)
```powershell
cd D:\fyp\camp-surv\backend
python -m venv .venv
.\.venv\Scripts\Activate.ps1
python -m pip install --upgrade pip
pip install -r requirements.txt
```

Create/configure `backend\.env` (DB credentials, secret, etc.). At minimum check:
- `DB_NAME`, `DB_USER`, `DB_PASSWORD`, `DB_HOST`, `DB_PORT`
- `CORS_ALLOWED_ORIGINS` (if needed)
- `FIGHT_MODEL_PATH` / `PERSON_MODEL_PATH` / `VIOLENCE_MODEL_PATH` only if you use custom paths

Run migrations and start backend:
```powershell
python manage.py migrate
python manage.py createsuperuser   # optional (Django superuser)
python manage.py runserver 0.0.0.0:8000
```

### D. Frontend setup
```powershell
cd D:\fyp\camp-surv\frontend
flutter pub get
flutter run -d chrome --dart-define=API_BASE=http://localhost:8000
```

If testing from another device on LAN, replace `localhost` with the Windows laptop IP:
```powershell
flutter run -d chrome --dart-define=API_BASE=http://<LAPTOP-IP>:8000
```

### E. Quick sanity checks
- Backend health/API loads: `http://localhost:8000/api/health/` (if available)
- Login works
- Camera exists in Camera Management
- Home page loads live feed (MJPEG)

## 2) When You Change Network (Wi-Fi / Router)

When network changes, the camera IP and laptop IP usually change.

### A. Find new laptop IP (Windows)
```powershell
ipconfig
```
Look for Wi-Fi IPv4 address (example: `192.168.1.20`).

### B. Find new camera IP
Option 1 (router admin page): check connected/DHCP devices.
Option 2 (scan): use a network scanner (or nmap if installed) on the same subnet.

If nmap is installed:
```powershell
nmap -sn 192.168.1.0/24
```

### C. Confirm camera RTSP URL
Test in VLC:
```text
rtsp://<CAMERA-IP>:554/
```

Or with ffprobe:
```powershell
ffprobe -rtsp_transport tcp -i rtsp://<CAMERA-IP>:554/
```

### D. Update the app/config with new IPs
1. **Camera stream URL (most important)**
   - Open app -> Camera Management -> edit camera
   - Update stream URL to new camera IP, e.g.:
     `rtsp://192.168.1.50:554/`

2. **Frontend API base (if needed)**
   - If frontend was started with old laptop IP, restart it with new one:
   ```powershell
   flutter run -d chrome --dart-define=API_BASE=http://<NEW-LAPTOP-IP>:8000
   ```

3. **Backend allowed hosts/CORS (if using LAN IP)**
   - In `backend/.env`, include new IP/host if required:
     - `ALLOWED_HOSTS=localhost,127.0.0.1,<NEW-LAPTOP-IP>`
     - `CORS_ALLOWED_ORIGINS=http://localhost:<port>,http://<NEW-LAPTOP-IP>:<port>`
   - Restart backend after `.env` changes.

### E. If live feed does not show
- Make sure only one process is using the camera RTSP (close VLC/old worker).
- Test the RTSP URL in VLC first.
- Test MJPEG URL in browser:
  `http://localhost:8000/api/cameras/<id>/live.mjpg`
- Restart backend and worker after IP/URL changes.

## 3) Running Fight + Person Detection (Live)

Use two terminals:

### Terminal 1 (backend)
```powershell
cd D:\fyp\camp-surv\backend
.\.venv\Scripts\Activate.ps1
python manage.py runserver 0.0.0.0:8000
```

### Terminal 2 (worker)
```powershell
cd D:\fyp\camp-surv\backend
.\.venv\Scripts\Activate.ps1
python manage.py run_camera_inference --camera-id 1 --no-display
```

Then open the app Home page:
- live feed should show person boxes and violence label/score
- violence events create incidents/alerts (with cooldown)

## 4) Basic Troubleshooting

- **`model not found`**: confirm `.pt` files exist in `backend\models\` and `ai\`.
- **RTSP works in VLC but not in app**: check camera URL in DB, restart worker/backend, ensure no duplicate RTSP connections.
- **App loads but API fails**: wrong `API_BASE` or backend not running / CORS issue.
- **DB errors**: PostgreSQL not running or wrong `.env` DB settings.
- **After network change nothing works**: update camera IP first, then laptop IP references (`API_BASE`, CORS/hosts if used).

## 5) Recommended Before Demo
- Reserve camera IP in router (DHCP reservation) to avoid IP changes.
- Keep one known working RTSP URL.
- Test VLC -> backend MJPEG URL -> app Home -> worker detection in this order.
