## Recommendation

- Use **MJPEG** for the live view in the app.
- The inference worker reads RTSP **once**, draws the overlays, and saves the latest annotated JPEG to Redis.
- Django reads that JPEG from Redis and streams it to the app.
- Don't open a second RTSP connection from the web endpoint:
  - Cheap cameras like the iCam365 often allow only 1-2 connections.
  - Decoding 1080p H.265 twice wastes CPU.
- Flow: `Camera -RTSP-> Worker (YOLO + rules + overlay) -> Redis (latest JPEG) -> Django /live.mjpg -> Flutter`. The worker also writes Incident/Alert rows to the DB.

## Worker core loop

- Reads RTSP and reconnects automatically on failure.
- Resizes frames to 960x540.
- Runs person detection every Nth frame.
- Checks each person's foot point against the zone polygon.
- Applies a cooldown to avoid alert spam.
- Draws the zone and boxes, then pushes the JPEG to Redis.

```python
import cv2, time, redis, numpy as np
from ultralytics import YOLO

r = redis.Redis()
model = YOLO("backend/models/yolov8n.pt")
ZONE = np.array([[100,200],[900,200],[900,700],[100,700]], np.int32)  # load from DB per camera
COOLDOWN, N = 30, 3  # seconds, infer every Nth frame
last_alert, i, boxes = 0, 0, []

def open_cap(url):
    cap = cv2.VideoCapture(url, cv2.CAP_FFMPEG)
    cap.set(cv2.CAP_PROP_BUFFERSIZE, 1)
    return cap

def run(cam_id, url):
    global last_alert, i, boxes
    cap = open_cap(url)
    while True:
        ok, frame = cap.read()
        if not ok:
            cap.release(); time.sleep(2); cap = open_cap(url); continue
        frame = cv2.resize(frame, (960, 540))
        i += 1
        if i % N == 0:
            res = model(frame, classes=[0], conf=0.4, verbose=False)[0]
            boxes = res.boxes.xyxy.cpu().numpy().astype(int)
            for x1, y1, x2, y2 in boxes:
                foot = (int((x1+x2)/2), int(y2))
                if cv2.pointPolygonTest(ZONE, foot, False) >= 0 and time.time()-last_alert > COOLDOWN:
                    last_alert = time.time()
                    create_incident(cam_id, "INTRUSION", frame)
        cv2.polylines(frame, [ZONE], True, (0,0,255), 2)
        for x1, y1, x2, y2 in boxes:
            cv2.rectangle(frame, (x1,y1), (x2,y2), (0,255,0), 2)
        r.set(f"cam:{cam_id}:jpg", cv2.imencode(".jpg", frame, [cv2.IMWRITE_JPEG_QUALITY, 70])[1].tobytes())
```

- Run the violence classifier in the same loop about once per second, with its own cooldown.

## Django endpoint

- Streams the latest JPEG from Redis as `multipart/x-mixed-replace`.
- Each viewer holds one open connection.
- Serve with ASGI or a threaded server, for example `uvicorn config.asgi:application`.

```python
# views.py
import time, redis
from django.http import StreamingHttpResponse
r = redis.Redis()

def live_mjpg(request, cam_id):
    def gen():
        last = None
        while True:
            jpg = r.get(f"cam:{cam_id}:jpg")
            if jpg and jpg != last:
                last = jpg
                yield (b"--frame\r\nContent-Type: image/jpeg\r\nContent-Length: "
                       + str(len(jpg)).encode() + b"\r\n\r\n" + jpg + b"\r\n")
            time.sleep(0.05)
    return StreamingHttpResponse(gen(), content_type="multipart/x-mixed-replace; boundary=frame")

# urls.py
path("api/cameras/<int:cam_id>/live.mjpg", live_mjpg)
```

## Flutter

- **Mobile/desktop:** use the `flutter_mjpeg` package.

```dart
Mjpeg(
  isLive: true,
  stream: 'http://<server>:8000/api/cameras/1/live.mjpg',
  error: (ctx, err, st) => const Center(child: Text('Camera offline')),
)
```

- **Flutter web:** browsers render MJPEG natively in an `<img>`, so wrap one in `HtmlElementView`.

```dart
import 'dart:ui_web' as ui;
import 'dart:html' as html;

ui.platformViewRegistry.registerViewFactory('live-cam', (int id) =>
  html.ImageElement()
    ..src = 'http://<server>:8000/api/cameras/1/live.mjpg'
    ..style.width = '100%'..style.height = '100%'..style.objectFit = 'contain');

// in build():
const HtmlElementView(viewType: 'live-cam')
```

## Other suggestions

- **UI:**
  - Make the home screen the live view with three buttons: Intrusion, Fight, Logging.
  - Move the upload test cards to a "Model Tests" page.
- **Single camera:**
  - Add an `is_primary` flag on `Camera`.
  - The worker reads that camera.
  - Store the zone polygon as JSON on it.
- **Status:**
  - Expose `/api/cameras/<id>/status` (FPS, last detection, running or not).
  - Later, push alerts over WebSocket.
- **Performance:**
  - Lower the resolution to 640 wide, or raise N.
  - Stream every frame but infer only every Nth.
- **Camera setup:**
  - Use the sub-stream if available (lower resolution, H.264).
  - Reserve the camera's IP in the router.
- **Upgrade path:**
  - Add MediaMTX for HLS or WebRTC for smoother video.
  - Draw overlays client-side from the status API.

## How hard is it?

- **Overall:** moderate, and most of it is already built.
- **Total time:** about 2-4 days for a working MVP.

| Part | Difficulty | Time |
|---|---|---|
| Worker reading RTSP + person detection | Easy (already exists) | done |
| Redis + Django MJPEG endpoint | Easy | 1-2 hours |
| Flutter live view widget | Easy | 1-2 hours |
| Intrusion rule (zone + cooldown) | Easy-medium | half a day |
| Zone drawing/config UI | Medium | 1 day |
| UI restructure (3 main buttons) | Easy | half a day |
| Tuning: CPU speed, false alerts, reconnects | Medium-hard | ongoing |

## Where it gets tough

- **Performance:** 1080p H.265 decoding plus YOLO on CPU can lag.
  - Fixes: resize frames, infer every Nth frame, use the sub-stream.
- **Flutter web:** the `HtmlElementView` trick can be fiddly with CORS and browser caching.
- **Real-world tuning:** accurate intrusion alerts without false alarms need testing, not just coding.
- **Stability:** camera drops, Wi-Fi hiccups and worker crashes must be handled for a real demo.

## Build order (test after each step)

- Step 1: MJPEG live view in the app, with no detection yet.
- Step 2: add person boxes to the stream.
- Step 3: add the intrusion zone rule.
- Step 4: add fight detection on top.
- Skip HLS/WebRTC unless MJPEG proves too slow. For a final year project demo, MJPEG is enough.
