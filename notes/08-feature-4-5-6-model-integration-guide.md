# 08 - Feature 4, 5, 6: Model Integration Guide (Fast)

- created on: 2026-12-09
- goal: implement **Feature 4 (Person Detection)**, complete **Feature 5 (Fight/Violence)**, and implement **Feature 6 (Rule Engine)** with minimal changes.
- stack fit: Django backend + existing `incidents/alerts/zones` + YOLO (Ultralytics) models.

## 1) Current state (what already exists)

- **Feature 4 (Person detection):** not implemented as pipeline. (Pretrained `yolov8n.pt` is enough; no training.)
- **Feature 5 (Fight/violence):** partially done.
  - Endpoint: `POST /api/detection/fight/` (`backend/apps/detection/views.py`)
  - Config: `FIGHT_MODEL_PATH` in `backend/config/settings.py` (default `backend/models/fight.pt`)
  - Works for image/video upload; model is lazy-loaded; returns detections/summary.
  - Missing: live camera/stream pipeline + auto-incident creation.
- **Feature 6 (Rule engine):** foundation only.
  - Models/APIs exist: `Zone`, `DetectionSetting` (`backend/apps/rules/models.py`, `views.py`, serializers).
  - Missing: actual evaluation logic (crowd/intrusion/loitering) and event generation.
- **Already usable for integration:** `Incident` model/types (`PERSON_DETECTED`, `CROWD`, `LOITERING`, `INTRUSION`, `VIOLENCE`), `create_alerts_for_incident()`, camera/zone config, audit.

## 2) The 3 model integrations (use these)

| # | Model | Purpose | File/source | Output used by |
|---|---|---|---|---|
| 1 | **YOLOv8 Person model** (`yolov8n.pt`, pretrained COCO) | Detect people (`class=0`) per frame; provides boxes + confidence + track IDs | Ultralytics auto-download or `backend/models/yolov8n.pt` | Feature 4 + Feature 6 rules |
| 2 | **Fight/Violence YOLO model** (custom `.pt`) | Detect fight/violence in frame/video | Put at `backend/models/fight.pt` or set `FIGHT_MODEL_PATH` (existing) | Feature 5 |
| 3 | **Violence video model (MobileNet+BiLSTM)** from notebook (optional/alternate) | Video-clip violence classification (sequence-based) | `ai/real-time-violence-detection-mobilenet-bi-lstm.ipynb` (export `.h5`/SavedModel) | Feature 5 (alternative/complement to #2) |

**Recommended fast path:** integrate **#1 + #2** first (same Ultralytics runtime), then add **#3** only if you need clip-level classification. Feature 6 is rule logic on #1 outputs (not a separate ML model).

## 3) Quick setup

```bash
cd backend
source .venv/bin/activate
pip install ultralytics opencv-python numpy
# (optional for model #3)
pip install tensorflow
```

Add model files:
```text
backend/models/yolov8n.pt      # optional; auto-downloads on first run
backend/models/fight.pt        # your fight model (required for feature 5)
```

Add env vars (`backend/.env`):
```env
PERSON_MODEL_PATH=models/yolov8n.pt
FIGHT_MODEL_PATH=models/fight.pt
PERSON_CONFIDENCE=0.40
FIGHT_CONFIDENCE=0.50
DETECTION_FRAME_SKIP=5
```

Add settings (`backend/config/settings.py`):
```python
PERSON_MODEL_PATH = os.getenv("PERSON_MODEL_PATH", str(BASE_DIR / "models" / "yolov8n.pt"))
FIGHT_MODEL_PATH = os.getenv("FIGHT_MODEL_PATH", str(BASE_DIR / "models" / "fight.pt"))  # already exists
```

## 4) Unified integration design (do this once)

Create a small detection service layer:
```text
backend/apps/detection/
  services/
    __init__.py
    model_registry.py   # lazy-load/cached models
    person_detector.py  # model #1
    fight_detector.py   # model #2 (reuse logic from views.py)
    rules_engine.py     # feature 6
    pipeline.py         # orchestrates per-frame processing
```

### 4.1 Model registry (single loader/cache)
```python
# model_registry.py
from ultralytics import YOLO
_MODELS = {}
def get_yolo(path: str):
    m = _MODELS.get(path)
    if m is None:
        m = YOLO(path)
        _MODELS[path] = m
    return m
```

### 4.2 Person detector (Feature 4, Model #1)
```python
# person_detector.py
def detect_people(model, frame, conf=0.4):
    # class 0 = person in COCO
    res = model.track(frame, conf=conf, classes=[0], persist=True, tracker="bytetrack.yaml", verbose=False)[0]
    people = []
    for b in (res.boxes or []):
        tid = int(b.id[0]) if b.id is not None else None
        x1,y1,x2,y2 = [float(v) for v in b.xyxy[0].tolist()]
        people.append({
            "track_id": tid,
            "confidence": float(b.conf[0]),
            "bbox_xyxy": [x1,y1,x2,y2],
            "centroid": [(x1+x2)/2, (y1+y2)/2],
            "foot": [(x1+x2)/2, y2],  # good point for zone intrusion
        })
    return people
```
Notes:
- Use `model.track(..., persist=True)` so `track_id` is stable (needed for loitering).
- For image-only endpoint, `predict()` is fine; for streams use `track()`.

### 4.3 Fight detector (Feature 5, Model #2)
Reuse existing logic from `FightDetectionView` (`_get_model/_extract_detections/_summarize`) by moving it into `services/fight_detector.py`.
```python
def detect_fight(model, frame, conf=0.5):
    res = model.predict(frame, conf=conf, verbose=False)[0]
    detections = extract_detections(res)  # moved from views.py
    summary = summarize(detections)        # moved from views.py
    return summary, detections
```
Keep current behavior: if labels are fight/violence -> positive; if custom single-class model returns detections -> positive.

### 4.4 Violence video model (Feature 5 optional, Model #3)
Only if using the MobileNet+BiLSTM notebook model:
```python
# violence_video_model.py (optional)
import numpy as np, cv2, tensorflow as tf
model = tf.keras.models.load_model("backend/models/violence_mobilenet_bilstm.h5")

def predict_clip(frames_bgr, input_size=(96,96), seq_len=16):
    # sample seq_len frames -> resize/normalize -> model.predict
    # return {"fight_detected": bool, "confidence": float}
    ...
```
Use this for uploaded video/recorded clip confirmation (second-stage check), not per-frame real-time.

## 5) Feature 4 implementation (Person Detection) - fast steps

1. **Add service + endpoint**
   - New endpoint: `POST /api/detection/person/` (image/video upload, like fight endpoint).
   - Input: `file`, optional `media_type`, `conf`.
   - Output: `person_count`, `detections[]` (bbox/conf/track_id), `model_path`.
2. **Filter person class only**: `classes=[0]`.
3. **(Optional but useful) create incident manually/auto**
   - Auto-create `Incident(type=PERSON_DETECTED, confidence=max_conf, metadata={"count": n, "boxes": [...]})` when needed.
   - For live mode, do NOT create incident on every frame; create on rule trigger or periodic summary.
4. **Frontend**: clone fight test page into a "Person Detection Test" page or add a mode selector.

Minimal API response shape:
```json
{"ok":true,"model":"yolov8n.pt","person_count":3,
 "detections":[{"track_id":1,"confidence":0.91,"bbox_xyxy":[...]}]}
```

## 6) Feature 5 completion (Fight/Violence) - fast steps

1. **Keep existing upload endpoint** (`/api/detection/fight/`) as manual test tool.
2. **Move reusable logic** from `views.py` to `services/fight_detector.py` (no behavior change).
3. **Add auto-incident creation option** for positive detections:
   - on positive result: create `Incident(type=VIOLENCE, severity=HIGH/CRITICAL, confidence=max_confidence, camera=<id if known>, metadata=result)`.
   - call `create_alerts_for_incident(incident)` (already exists).
4. **Live/stream hook** (minimal): in camera worker, run fight model every Nth frame (`DETECTION_FRAME_SKIP`) to save CPU/GPU.
5. **Model #3 (optional)**: if using MobileNet+BiLSTM, run it on a short clip when YOLO fight score is borderline (e.g. 0.4-0.6) for confirmation.

## 7) Feature 6 implementation (Rule engine) - fast steps

Feature 6 uses **person detections (Model #1) + Zone/DetectionSetting config**.

### Rules
- **CROWD**: `person_count >= crowd_threshold` (global/camera setting or CROWD zone).
- **INTRUSION**: a person's `foot`/centroid point is inside an active `RESTRICTED` zone polygon.
- **LOITERING**: same tracked person stays inside `LOITERING/MONITORING` zone for `>= loiter_seconds`.

### Implementation
1. **Load config per camera**
   - `Zone.objects.filter(camera=camera, is_active=True)`
   - `DetectionSetting` for camera, fallback to global (`apps.rules.models` already supports this).
2. **Geometry helper**
```python
# point-in-polygon (ray casting)
def point_in_polygon(x, y, poly):
    inside=False; n=len(poly)
    for i in range(n):
        x1,y1=poly[i]["x"], poly[i]["y"]
        x2,y2=poly[(i+1)%n]["x"], poly[(i+1)%n]["y"]
        if ((y1>y)!=(y2>y)) and (x < (x2-x1)*(y-y1)/(y2-y1+1e-9)+x1):
            inside = not inside
    return inside
```
   - Normalize coordinates: store/use same space (pixel or normalized 0..1). Convert bbox point to normalized if zones are normalized.
3. **Track state (in memory per camera worker)**
```python
loiter_state = {}  # key=(zone_id, track_id) -> first_seen_ts
last_alert_ts = {} # key=(camera_id, rule, zone_id, track_id?) -> ts (cooldown)
```
4. **Evaluate per frame**
```python
def evaluate(camera, frame_size, people, zones, setting, now):
    events = []
    # crowd (frame-level)
    if len(people) >= setting.crowd_threshold:
        events.append(("CROWD", {"people_count": len(people)}))
    for z in zones:
        inside = [p for p in people if point_in_polygon(*p["foot"], z.geometry)]
        if z.zone_type=="RESTRICTED" and inside:
            for p in inside: events.append(("INTRUSION", {"zone_id": z.id, "track_id": p["track_id"]}))
        if z.zone_type=="CROWD" and len(inside) >= (z.crowd_threshold or setting.crowd_threshold):
            events.append(("CROWD", {"zone_id": z.id, "people_count": len(inside)}))
        if z.zone_type in ("LOITERING","MONITORING"):
            # update loiter_state and emit LOITERING when dwell >= threshold
            ...
    return dedupe_with_cooldown(events, setting.alert_cooldown_seconds)
```
5. **Emit incident + alert**
```python
incident = Incident.objects.create(camera=camera, type=type, severity=..., confidence=..., metadata=meta)
create_alerts_for_incident(incident)  # existing service
```
6. **Cooldown/dedupe** (important): use `alert_cooldown_seconds` from `DetectionSetting` to avoid alert spam.

## 8) One pipeline to run all 3 together (recommended)

For each camera frame (sample every N frames):
1. Read frame from RTSP/HTTP (`cv2.VideoCapture`).
2. **Model #1 (person)** -> `people[]`.
3. **Feature 6 rules** -> may create CROWD/INTRUSION/LOITERING incidents.
4. Every Mth frame (or when people present), run **Model #2 (fight YOLO)** -> may create VIOLENCE incident.
5. (Optional) if borderline violence, collect clip buffer and confirm with **Model #3 (MobileNet+BiLSTM)**.
6. Save snapshot evidence (`cv2.imwrite`) and attach to incident; call `create_alerts_for_incident()`.

Suggested worker command:
```bash
python manage.py run_detection --camera-id 1
# or: python ai_engine/worker.py --camera-id 1
```

Minimal worker loop (pseudo):
```python
cap = cv2.VideoCapture(camera.stream_url)
person_model = get_yolo(settings.PERSON_MODEL_PATH)
fight_model = get_yolo(settings.FIGHT_MODEL_PATH)
while True:
    ok, frame = cap.read()
    if not ok: reconnect(); continue
    if frame_idx % frame_skip: continue
    people = detect_people(person_model, frame, conf=setting.person_confidence)
    for ev in evaluate(...): create_incident_and_alert(ev)
    if frame_idx % fight_every == 0:
        summary, dets = detect_fight(fight_model, frame)
        if summary["fight_detected"]: create_incident_and_alert("VIOLENCE", ...)
```

## 9) Where to plug into this codebase (exact files)

- Add: `backend/apps/detection/services/*.py` (new)
- Refactor: `backend/apps/detection/views.py` (reuse fight logic from service; add person endpoint)
- Add endpoint: `backend/config/urls.py` -> `path("api/detection/person/", PersonDetectionView.as_view())`
- Use existing: `backend/apps/rules/models.py` (`Zone`, `DetectionSetting`)
- Use existing: `backend/apps/incidents/models.py` + `create_alerts_for_incident()`
- Add worker: `backend/apps/detection/management/commands/run_detection.py` (or `ai_engine/worker.py`)
- Frontend (optional): add person-detect test page similar to `frontend/lib/features/detection/fight_detection_page.dart`

## 10) Fast testing checklist

- [ ] `yolov8n.pt` detects people on sample image/video (`classes=[0]`).
- [ ] `/api/detection/fight/` returns positive on known fight clip with `fight.pt`.
- [ ] Restricted zone: walking person inside polygon creates `INTRUSION` incident once (cooldown works).
- [ ] Crowd: > threshold people creates `CROWD` incident.
- [ ] Loitering: same track ID inside zone for > N seconds creates `LOITERING`.
- [ ] Each created incident generates alert records (check `/api/alerts/`).
- [ ] CPU ok: frame skipping enabled; no duplicate incident spam.

## 11) Practical notes / pitfalls

- **RTSP**: OpenCV RTSP may fail on some codecs; use FFmpeg backend/gateway if needed.
- **Coordinates**: keep zone geometry and bbox points in the same coordinate system (normalize both to 0..1).
- **Performance**: run person model every frame-skip; run fight model less often; use `yolov8n`/small model.
- **No training needed** for person detection. Fight model must be provided (`.pt`).
- **Model #3 (BiLSTM)** expects frame sequences (clip), not single images; treat as secondary classifier.
- **Do not spam incidents**: enforce cooldown (`DetectionSetting.alert_cooldown_seconds`) and per-track dedupe.
