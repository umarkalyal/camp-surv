# Violence Predictor (YOLOv8 Classification)

## Overview
The violence predictor uses the trained YOLOv8 classification model at `ai/violence_yolov8_cls.pt` to classify uploaded images or videos as `Violence` or `NonViolence`.

## Components

### Model
- Path: `ai/violence_yolov8_cls.pt`
- Type: YOLOv8 image classification (`ultralytics.YOLO`, classification weights)
- Classes: `NonViolence`, `Violence`
- Input size: `224x224`
- Decision threshold: `0.32` (violence score >= threshold => `Violence`)

### Backend
- Endpoint: `POST /api/detection/violence/`
- Request: `multipart/form-data`
  - `file`: image or video file
  - `media_type` (optional): `image` or `video` (auto-detected from extension when omitted)
- Response fields:
  - `ok`, `media_type`, `filename`, `model_path`
  - `label` (`Violence` or `NonViolence`)
  - `violence_score` (average violence probability across analyzed frames)
  - `is_violent` (boolean)
  - `threshold`
  - `frames_analyzed`
  - `frame_scores` (per-frame violence probabilities)

Implementation:
- Service: `backend/apps/detection/services/violence_classifier.py`
- View: `backend/apps/detection/views.py` (`ViolenceClassificationView`)
- URL route: `backend/config/urls.py` (`/api/detection/violence/`)

### Frontend
- Page: `frontend/lib/features/detection/violence_predictor_page.dart`
- Route: `/detect/violence`
- Dashboard entry: Home page card "Violence Predictor"
- API call: `frontend/lib/features/detection/detection_repository.dart` (`classifyViolence`)

## How It Works

1. The user selects an image or video from the Violence Predictor page.
2. The Flutter app sends the file to `POST /api/detection/violence/` as multipart form data.
3. The backend saves the upload to a temporary file and loads the YOLOv8 classification model (cached after first load).
4. For an image:
   - The image is read with OpenCV.
   - It is padded to a square and resized to `224x224`.
   - The model predicts class probabilities.
   - The probability for the `Violence` class is used as the frame score.
5. For a video:
   - OpenCV reads the video frame count.
   - Up to 16 frames are sampled uniformly across the video.
   - Each sampled frame is padded/resized to `224x224`.
   - The model predicts violence probability for each sampled frame.
   - Frame probabilities are averaged into a final `violence_score`.
6. The backend compares `violence_score` with the configured threshold (`0.32`).
   - If `violence_score >= 0.32`, result is `Violence`.
   - Otherwise, result is `NonViolence`.
7. The API returns the label, score, threshold, analyzed frame count, and per-frame scores.
8. The Flutter page displays the result and frame-level scores.

## Configuration
Configured in `backend/config/settings.py` (can be overridden via `.env`):

```env
VIOLENCE_MODEL_PATH=../ai/violence_yolov8_cls.pt
VIOLENCE_THRESHOLD=0.32
VIOLENCE_IMG_SIZE=224
VIOLENCE_VIDEO_FRAMES=16
```

## Manual Test
1. Start backend:
   ```bash
   cd backend
   python manage.py runserver
   ```
2. Start Flutter app and open the dashboard.
3. Open **Violence Predictor**.
4. Upload an image/video and click **Run prediction**.
5. Confirm the API returns a label, violence score, and frame scores.
