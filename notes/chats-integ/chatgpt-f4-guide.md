Theek hai. Hum pehle **Feature 4: Person Detection** complete karenge. Isko step-by-step implement karenge, taake tum har step execute karo, test karo aur phir next step par jao.

Hamari approach ye hogi:

1. Pretrained YOLOv8n model download karna.
2. Django backend mein Ultralytics integrate karna.
3. Person Detection service create karna.
4. Django API endpoint banana.
5. Image aur video par detection test karna.
6. Frontend se API integrate karna.
7. Baad mein isi detection output ko Feature 6 (Rule Engine) mein reuse karna.

**Important:** Person detection ke liye custom training ki zaroorat nahi. YOLOv8n ka pretrained COCO model use karenge. Is model mein `person` class ka ID `0` hai.

# **Feature 4: Person Detection Implementation**

## **Step 1: YOLOv8n model download karo**

[Object Detection And Instance Segmentation Using YOLO v8 - File Exchange - MATLAB Central](https://images.openai.com/static-rsc-4/uN7rdaj1fvt4nJxq29Qj0YPVdduu8yIwjJO71hG2bI-Srirrbw14OACIBElBIo9QQ_yFez9z0UhC4HcojZPbGq28x8eYE-UAJwK6x_q1ALXTW3MC9FSf5ztoPu5NBqnUsNmfdkMKgS8ddwNCd0jSMwIOW_oM3LWRhba7AoclOn0?purpose=inline)

**YOLOv8n (Nano)**

Recommended

Pretrained COCO model · Lightweight · Person class available

Official source: [Ultralytics YOLOv8 documentation](https://docs.ultralytics.com/models/yolov8/?utm_source=chatgpt.com)

Tumhare project mein model yahan store hoga:

```
backend/
└── models/
    └── yolov8n.pt
```

Terminal open karo:

```
cd your-project/backend
```

Agar `models` directory nahi hai:

```
mkdir -p models
```

Ab model download karo:

```
curl -L \
  https://github.com/ultralytics/assets/releases/download/v8.3.0/yolov8n.pt \
  -o models/yolov8n.pt
```

Download verify karo:

```
ls -lh models/yolov8n.pt
file models/yolov8n.pt
```

Expected: approximately 6 MB ka `.pt` model file.

Agar `curl` se download fail ho, official Ultralytics model documentation se alternative download source use kar sakte ho.

## **Step 2: Ultralytics install karo**

Backend virtual environment activate karo:

```
source .venv/bin/activate
```

Install dependencies:

```
pip install ultralytics opencv-python numpy
```

Verify:

```
python -c "import ultralytics; print(ultralytics.__version__)"
```

Check OpenCV:

```
python -c "import cv2; print(cv2.__version__)"
```

## **Step 3: Model ko independently test karo**

Abhi Django mein koi code change nahi karna. Pehle confirm karna hai ke model properly load ho raha hai.

Backend directory mein:

```
python
```

Python shell mein:

```
from ultralytics import YOLOmodel = YOLO("models/yolov8n.pt")print(model.names)
```

Output mein kuch is tarah classes honi chahiye:

```
{    0: 'person',    1: 'bicycle',    2: 'car',    ...}
```

Ab model successfully load ho raha hai to next test ke liye image chahiye.

Test image download karo:

```
mkdir -p test_data

curl -L \
  https://ultralytics.com/images/bus.jpg \
  -o test_data/bus.jpg
```

Python shell mein:

```
results = model.predict(    source="test_data/bus.jpg",    classes=[0],    conf=0.40,    save=True,    verbose=False)print("People detected:", len(results[0].boxes))
```

Expected:

- Image mein people detect honge.
- Bounding boxes generate hongi.
- Annotated image `runs/detect/predict/` mein save hogi.

[How to Running YOLOv8 Object Detection Model on UNIHIKER Single Board Computer](https://images.openai.com/static-rsc-4/g3MmZA2DSrjpzxNqpLDAvZRSvk9c19lXJRhqx8CEoD-Tp5NTD3aoXYC_muSWiIHiFf4w7iagdqo4Z1DA3WXC_oNE_LfYxv5fFDqHT01Il5X1hiwQFJIeQloiisnbGcYU3BFXOLmgSqzKY3Lsp04kpteMv28NFtfTpoVx5pFdPuc?purpose=inline)

[unihiker.com](https://www.unihiker.com/new-17378.html?utm_source=chatgpt.com)

Agar ye test successful hai, iska matlab model aur inference dono properly working hain.

## **Step 4: Configure Django settings**

Ab `backend/config/settings.py` open karo.

Ensure ye imports available hain:

```
import osfrom pathlib import Path
```

Person model ki configuration add karo:

```
PERSON_MODEL_PATH = os.getenv(    "PERSON_MODEL_PATH",    str(BASE_DIR / "models" / "yolov8n.pt"))PERSON_CONFIDENCE = float(    os.getenv("PERSON_CONFIDENCE", "0.40"))
```

Ab `backend/.env` mein:

```
PERSON_MODEL_PATH=models/yolov8n.pt
PERSON_CONFIDENCE=0.40
```

Agar tumhara existing environment loader `.env` read kar raha hai to ye automatically available ho jayega.

Verify:

```
python manage.py shell
```

```
from django.conf import settingsprint(settings.PERSON_MODEL_PATH)print(settings.PERSON_CONFIDENCE)
```

Path correct hona chahiye.

## **Step 5: Person Detection service create karo**

Ab hum model loading aur detection logic ko Django views se separate rakhenge.

Directory structure:

```
backend/apps/detection/
├── services/
│   ├── __init__.py
│   ├── model_registry.py
│   └── person_detector.py
├── views.py
└── ...
```

Directories create karo:

```
mkdir -p apps/detection/services
touch apps/detection/services/__init__.py
touch apps/detection/services/model_registry.py
touch apps/detection/services/person_detector.py
```

**5.1 Model registry**

`apps/detection/services/model_registry.py`

```
from ultralytics import YOLO_MODELS = {}def get_yolo(model_path):    if model_path not in _MODELS:        _MODELS[model_path] = YOLO(model_path)    return _MODELS[model_path]
```

Iska faida:

- Model har API request par reload nahi hoga.
- Ek hi model instance reuse hoga.
- Future mein fight detection model bhi isi registry se load kar sakte ho.

**5.2 Person detector**

`apps/detection/services/person_detector.py`

```
from apps.detection.services.model_registry import get_yolodef detect_people(frame, confidence=0.40, tracking=False):    model = get_yolo_model()    if tracking:        result = model.track(            frame,            conf=confidence,            classes=[0],            persist=True,            tracker="bytetrack.yaml",            verbose=False        )[0]    else:        result = model.predict(            frame,            conf=confidence,            classes=[0],            verbose=False        )[0]    people = []    for box in result.boxes:        x1, y1, x2, y2 = map(            float,            box.xyxy[0].tolist()        )        track_id = None        if box.id is not None:            track_id = int(box.id[0])
```

Ab tumhare paas reusable function hai:

```
people = detect_people(    frame,    confidence=0.40)
```

Iska output Feature 6 mein bhi use hoga.

**Important distinction:**

- `predict()` image detection ke liye.
- `track()` video/live stream ke liye.
- `track_id` loitering rule ke liye future mein important hoga.

## **Step 6: Django API endpoint banao**

Ab hum frontend ya Postman se image upload kar sakenge.

Endpoint:

```
POST /api/detection/person/
```

Request:

- `file`: image
- `conf`: optional confidence threshold

`apps/detection/views.py` mein existing code preserve karte hue ye view add karo:

```
import cv2import numpy as npfrom rest_framework.views import APIViewfrom rest_framework.response import Responsefrom rest_framework import statusfrom rest_framework.parsers import MultiPartParser, FormParserfrom django.conf import settingsfrom apps.detection.services.person_detector import detect_peopleclass PersonDetectionView(APIView):    parser_classes = [MultiPartParser, FormParser]    def post(self, request):        uploaded_file = request.FILES.get("file")        if not uploaded_file:            return Response(                {"ok": False, "error": "No file provided"},                status=status.HTTP_400_BAD_REQUEST            )        try:            confidence = float(                request.data.get(                    "conf",                    settings.PERSON_CONFIDENCE                )            )            if not 0 < confidence <= 1:
```

Ye initial image-only endpoint hai. Is se pehle image detection verify karenge, phir isi service ko video processing mein reuse karenge.

## **Step 7: URL register karo**

`backend/config/urls.py` open karo.

Existing imports ke saath:

```
from apps.detection.views import PersonDetectionView
```

URL patterns mein:

```
path(    "api/detection/person/",    PersonDetectionView.as_view(),    name="person-detection"),
```

Ensure `path` already `django.urls` se imported hai.

Ab endpoint available hai:

```
POST http://127.0.0.1:8000/api/detection/person/
```

## **Step 8: Run Django and test API**

Start backend:

```
python manage.py runserver
```

Ab doosra terminal open karo aur test image upload karo:

```
curl -X POST \
  http://127.0.0.1:8000/api/detection/person/ \
  -F "file=@test_data/bus.jpg" \
  -F "conf=0.40"
```

Expected response:

```
{
  "ok": true,
  "model": "yolov8n.pt",
  "person_count": 4,
  "image_size": {
    "width": 810,
    "height": 1080
  },
  "detections": [
    {
      "track_id": null,
      "confidence": 0.91,
      "class_id": 0,
      "class_name": "person",
      "bbox_xyxy": [100, 120, 250, 600],
      "centroid": [175, 360],
      "foot": [175, 600]
    }
  ]
}
```

Illustrative response only. Actual count, confidence and coordinates depend on the image and model inference.

Test different confidence values:

```
# More detections, potentially more false positives
-F "conf=0.25"

# More conservative detection
-F "conf=0.65"
```

Agar API response successfully aa raha hai, Feature 4 ka image-detection backend ready hai.

## **Step 9: Video detection integrate karo**

Ab isi service ko video ke liye reuse karenge. Naya model download karne ki zaroorat nahi.

`apps/detection/services/person_detector.py` mein ye function add karo:

```
import cv2def detect_people_video(video_path, confidence=0.40, frame_skip=5):    model = get_yolo_model()    cap = cv2.VideoCapture(video_path)    if not cap.isOpened():        raise ValueError("Unable to open video")    results = []    frame_index = 0    total_people = 0    max_people = 0    try:        while True:            success, frame = cap.read()            if not success:                break            frame_index += 1            if frame_index % frame_skip != 0:                continue            people = detect_people(                frame,                confidence=confidence,                tracking=True            )
```

Is approach mein:

- Har fifth frame process hoga.
- ByteTrack tracking IDs maintain karne ki koshish karega.
- Har processed frame ka person count milega.
- Maximum simultaneous people ka count milega.

Note: `total_detections` unique people nahi hain. Ek hi person multiple frames mein count hoga.

**API mein video support**

Ab `views.py` mein video processing ke imports add karo:

```
import osimport tempfilefrom apps.detection.services.person_detector import (    detect_people,    detect_people_video)
```

Existing `PersonDetectionView.post()` mein image decoding se pehle video handling add karo:

```
is_video = uploaded_file.content_type.startswith("video/")if is_video:    suffix = os.path.splitext(uploaded_file.name)[1] or ".mp4"    with tempfile.NamedTemporaryFile(        suffix=suffix,        delete=True    ) as temp_file:        for chunk in uploaded_file.chunks():            temp_file.write(chunk)        temp_file.flush()        video_result = detect_people_video(            temp_file.name,            confidence=confidence,            frame_skip=5        )    return Response({        "ok": True,        "model": "yolov8n.pt",        **video_result    })
```

Ye block image decoding wale section se pehle hona chahiye. Existing image processing code uske baad rahega.

Video test:

```
curl -X POST \
  http://127.0.0.1:8000/api/detection/person/ \
  -F "file=@test_data/test_video.mp4" \
  -F "conf=0.40"
```

`test_video.mp4` ki jagah apni actual video file ka path use karna.

**Performance note:** Ye initial synchronous implementation hai. Long videos ke liye request timeout aur memory considerations hongi. Production/live CCTV mein dedicated background camera worker use karna behtar hai.

## **Step 10: Frontend integration**

Tumhare existing Flutter project mein fight detection page hai:

```
frontend/lib/features/detection/
└── fight_detection_page.dart
```

Usi pattern ko follow karke new page banao:

```
frontend/lib/features/detection/
├── fight_detection_page.dart
└── person_detection_page.dart
```

Person Detection page ka flow:

**Upload Image / Video**

**POST /api/detection/person/**

Multipart file + confidence

**YOLOv8n Inference**

Person class = 0

**Person Count**

# **N**

**Bounding Boxes**

Frontend par ye information display karna:

1. Uploaded image/video preview.
2. Total detected people.
3. Confidence score per detection.
4. Bounding boxes.
5. Video ke liye frame-wise count.

API response ke `detections` ko use karke bounding boxes draw kar sakte ho.

## **Step 11: Final verification checklist**

Complete these tests before moving to Feature 5 or 6.

- `yolov8n.pt` successfully downloaded.
- Ultralytics installed in backend virtual environment.
- Model loads without errors.
- Person class `0` is detected.
- Django image endpoint returns correct response.
- Video endpoint processes sampled frames.
- ByteTrack returns track IDs where tracking is available.
- Different confidence values work.
- Invalid images/videos return proper errors.
- Frontend displays detection results.

## **Final project structure**

After completing Feature 4, your relevant backend structure should look like this:

```
backend/
├── models/
│   ├── yolov8n.pt
│   └── fight.pt
│
├── apps/
│   └── detection/
│       ├── services/
│       │   ├── __init__.py
│       │   ├── model_registry.py
│       │   └── person_detector.py
│       │
│       └── views.py
│
├── config/
│   ├── settings.py
│   └── urls.py
│
└── .env
```

## **Important implementation decisions**

| Component         | Decision                       |
| ----------------- | ------------------------------ |
| Model             | YOLOv8n pretrained             |
| Training          | Not required                   |
| Person class      | 0                              |
| Image inference   | `predict()`                    |
| Video inference   | `track()`                      |
| Tracking          | ByteTrack                      |
| Confidence        | 0.40 initially                 |
| Frame skipping    | Every 5th frame                |
| Incident creation | Defer to Rule Engine initially |

**One important thing:** Abhi person detect hone par automatically `PERSON_DETECTED` incident create mat karna. CCTV mein har frame par multiple people detect honge, jis se incidents aur alerts ki unnecessary quantity generate hogi. Feature 6 mein hum rules aur cooldown ke through decide karenge ke kab actual incident create karna hai.

## **Tumhara immediate next task**

Meri recommendation hai ke pehle Steps 1–8 complete karo. Video aur frontend integration par tab jao jab image API successfully work kar rahi ho.

**Ek cheez aur:** Tumhare existing `views.py`, `settings.py` aur `urls.py` ka actual code mere paas nahi hai. Is liye upar diya gaya code integration template hai, guaranteed drop-in patch nahi. Existing fight detection implementation aur imports ko preserve karna zaroori hai.

Agar tum `backend/apps/detection/views.py` share kar do, main usi existing architecture ke mutabiq Person Detection integrate karne ka exact code de sakta hoon, bina tumhari Fight Detection functionality disturb kiye.
