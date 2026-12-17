"""Detection endpoints (YOLO, pluggable)."""

from __future__ import annotations

import os
import tempfile
from pathlib import Path

from django.conf import settings
from rest_framework import status
from rest_framework.parsers import FormParser, MultiPartParser
from rest_framework.permissions import AllowAny
from rest_framework.response import Response
from rest_framework.views import APIView

from apps.detection.services.person_detector import (
    detect_people_in_image,
    detect_people_in_video,
    load_person_model,
)
from apps.detection.services.violence_classifier import (
    classify_image,
    classify_video,
    load_violence_model,
)

_MODEL = None
_MODEL_PATH = None


def _get_model():
    """Load YOLO model lazily from configured path."""
    global _MODEL, _MODEL_PATH

    model_path = Path(getattr(settings, "FIGHT_MODEL_PATH", "models/fight.pt"))
    if not model_path.is_absolute():
        model_path = Path(settings.BASE_DIR) / model_path
    model_path = model_path.resolve()

    if not model_path.exists():
        raise FileNotFoundError(
            f"Fight detection model not found at: {model_path}. "
            "Place your downloaded .pt model there or set FIGHT_MODEL_PATH in .env."
        )

    if _MODEL is None or _MODEL_PATH != str(model_path):
        try:
            from ultralytics import YOLO  # type: ignore
        except ImportError as exc:
            raise RuntimeError(
                "ultralytics is not installed. Install ML deps: pip install ultralytics opencv-python"
            ) from exc
        _MODEL = YOLO(str(model_path))
        _MODEL_PATH = str(model_path)

    return _MODEL, str(model_path)


def _is_fight_label(label: str) -> bool:
    value = (label or "").lower()
    keywords = ["fight", "violence", "violent", "abnormal", "assault"]
    return any(k in value for k in keywords)


def _extract_detections(result) -> list[dict]:
    detections = []
    names = getattr(result, "names", {}) or {}
    boxes = getattr(result, "boxes", None)
    if boxes is None:
        return detections

    for box in boxes:
        cls_id = int(box.cls[0]) if box.cls is not None else -1
        conf = float(box.conf[0]) if box.conf is not None else 0.0
        label = names.get(cls_id, str(cls_id))
        xyxy = box.xyxy[0].tolist() if box.xyxy is not None else None
        detections.append(
            {
                "label": label,
                "confidence": round(conf, 4),
                "class_id": cls_id,
                "bbox_xyxy": [round(float(v), 2) for v in xyxy] if xyxy else None,
            }
        )
    return detections


def _summarize(detections: list[dict]) -> dict:
    if not detections:
        return {"fight_detected": False, "max_confidence": 0.0, "labels": []}

    labels = sorted({d["label"] for d in detections})
    max_conf = max(d["confidence"] for d in detections)

    # If labels explicitly indicate fight/violence use them; otherwise any detection counts.
    fight_like = [d for d in detections if _is_fight_label(d["label"])]
    if fight_like:
        fight_detected = True
        max_conf = max(d["confidence"] for d in fight_like)
    else:
        # For single-class/custom models where class name may be unknown, treat detections as positive.
        fight_detected = len(detections) > 0

    return {"fight_detected": fight_detected, "max_confidence": round(max_conf, 4), "labels": labels}


def _run_on_image(model, image_path: str) -> dict:
    results = model.predict(source=image_path, verbose=False)
    detections = []
    for r in results:
        detections.extend(_extract_detections(r))
    summary = _summarize(detections)
    return {
        **summary,
        "frames_analyzed": 1,
        "detections": detections,
    }


def _run_on_video(model, video_path: str, sample_frames: int = 12) -> dict:
    try:
        import cv2  # type: ignore
    except ImportError as exc:
        raise RuntimeError(
            "opencv-python is not installed. Install ML deps: pip install opencv-python"
        ) from exc

    cap = cv2.VideoCapture(video_path)
    if not cap.isOpened():
        raise ValueError("Could not open uploaded video.")

    total_frames = int(cap.get(cv2.CAP_PROP_FRAME_COUNT) or 0)
    if total_frames <= 0:
        total_frames = sample_frames

    sample_frames = max(1, min(int(sample_frames), 60))
    frame_indexes = {
        min(total_frames - 1, int(i * total_frames / sample_frames))
        for i in range(sample_frames)
    }

    detections = []
    analyzed = 0
    frame_no = 0
    try:
        while True:
            ok, frame = cap.read()
            if not ok:
                break
            if frame_no in frame_indexes:
                analyzed += 1
                results = model.predict(source=frame, verbose=False)
                for r in results:
                    for det in _extract_detections(r):
                        det["frame_index"] = frame_no
                        detections.append(det)
            frame_no += 1
    finally:
        cap.release()

    # If frame count metadata was bad, fall back to direct prediction on video source.
    if analyzed == 0:
        results = model.predict(source=video_path, verbose=False, stream=True, max_det=20)
        for idx, r in enumerate(results):
            analyzed += 1
            for det in _extract_detections(r):
                det["frame_index"] = idx
                detections.append(det)
            if analyzed >= sample_frames:
                break

    summary = _summarize(detections)
    # Keep response small: return top detections only.
    top = sorted(detections, key=lambda d: d.get("confidence", 0), reverse=True)[:50]
    return {
        **summary,
        "frames_analyzed": analyzed,
        "detections": top,
        "total_detections": len(detections),
    }


class FightDetectionView(APIView):
    """Upload an image/video and run fight detection using configured YOLO model."""

    permission_classes = [AllowAny]
    authentication_classes = []
    parser_classes = [MultiPartParser, FormParser]
    throttle_scope = "detection"

    def post(self, request):
        upload = request.FILES.get("file")
        if not upload:
            return Response(
                {"error": {"code": "missing_file", "message": "Upload a file using the 'file' field.", "details": None}},
                status=status.HTTP_400_BAD_REQUEST,
            )

        suffix = Path(upload.name or "upload").suffix.lower()
        media_type = (request.data.get("media_type") or "").lower().strip()
        if not media_type:
            if suffix in {".mp4", ".avi", ".mov", ".mkv", ".webm"}:
                media_type = "video"
            else:
                media_type = "image"

        sample_frames = int(request.data.get("sample_frames", 12) or 12)

        try:
            model, model_path = _get_model()
        except FileNotFoundError as exc:
            return Response(
                {"error": {"code": "model_not_found", "message": str(exc), "details": {"expected_path": str(getattr(settings, 'FIGHT_MODEL_PATH', 'models/fight.pt'))}}},
                status=status.HTTP_400_BAD_REQUEST,
            )
        except RuntimeError as exc:
            return Response(
                {"error": {"code": "ml_dependency_missing", "message": str(exc), "details": None}},
                status=status.HTTP_500_INTERNAL_SERVER_ERROR,
            )

        tmp_path = None
        try:
            with tempfile.NamedTemporaryFile(delete=False, suffix=suffix or ".bin") as tmp:
                for chunk in upload.chunks():
                    tmp.write(chunk)
                tmp_path = tmp.name

            if media_type == "video":
                result = _run_on_video(model, tmp_path, sample_frames=sample_frames)
            else:
                result = _run_on_image(model, tmp_path)

            return Response(
                {
                    "ok": True,
                    "media_type": media_type,
                    "filename": upload.name,
                    "model_path": model_path,
                    **result,
                },
                status=status.HTTP_200_OK,
            )
        except ValueError as exc:
            return Response(
                {"error": {"code": "invalid_media", "message": str(exc), "details": None}},
                status=status.HTTP_400_BAD_REQUEST,
            )
        except Exception as exc:
            return Response(
                {"error": {"code": "detection_failed", "message": f"Detection failed: {exc}", "details": None}},
                status=status.HTTP_500_INTERNAL_SERVER_ERROR,
            )
        finally:
            if tmp_path and os.path.exists(tmp_path):
                try:
                    os.remove(tmp_path)
                except OSError:
                    pass


class PersonDetectionView(APIView):
    """Upload an image/video and run pretrained YOLO person detection (COCO class 0)."""

    permission_classes = [AllowAny]
    authentication_classes = []
    parser_classes = [MultiPartParser, FormParser]
    throttle_scope = "detection"

    def post(self, request):
        upload = request.FILES.get("file")
        if not upload:
            return Response(
                {"error": {"code": "missing_file", "message": "Upload a file using the 'file' field.", "details": None}},
                status=status.HTTP_400_BAD_REQUEST,
            )

        suffix = Path(upload.name or "upload").suffix.lower()
        media_type = (request.data.get("media_type") or "").lower().strip()
        if not media_type:
            if suffix in {".mp4", ".avi", ".mov", ".mkv", ".webm"}:
                media_type = "video"
            else:
                media_type = "image"

        try:
            conf = float(request.data.get("conf", getattr(settings, "PERSON_CONFIDENCE", 0.4)))
        except (TypeError, ValueError):
            return Response(
                {"error": {"code": "invalid_confidence", "message": "conf must be a number between 0 and 1.", "details": None}},
                status=status.HTTP_400_BAD_REQUEST,
            )
        if conf <= 0 or conf > 1:
            return Response(
                {"error": {"code": "invalid_confidence", "message": "conf must be between 0 and 1.", "details": None}},
                status=status.HTTP_400_BAD_REQUEST,
            )

        try:
            sample_frames = int(request.data.get("sample_frames", 12) or 12)
        except (TypeError, ValueError):
            sample_frames = 12

        model_path = getattr(settings, "PERSON_MODEL_PATH", "models/yolov8n.pt")
        try:
            model, resolved_model_path = load_person_model(str(model_path))
        except FileNotFoundError as exc:
            return Response(
                {"error": {"code": "model_not_found", "message": str(exc), "details": {"expected_path": str(model_path)}}},
                status=status.HTTP_400_BAD_REQUEST,
            )
        except RuntimeError as exc:
            return Response(
                {"error": {"code": "ml_dependency_missing", "message": str(exc), "details": None}},
                status=status.HTTP_500_INTERNAL_SERVER_ERROR,
            )

        tmp_path = None
        try:
            with tempfile.NamedTemporaryFile(delete=False, suffix=suffix or ".bin") as tmp:
                for chunk in upload.chunks():
                    tmp.write(chunk)
                tmp_path = tmp.name

            if media_type == "video":
                result = detect_people_in_video(model, tmp_path, conf=conf, sample_frames=sample_frames)
            else:
                result = detect_people_in_image(model, tmp_path, conf=conf)

            return Response(
                {
                    "ok": True,
                    "media_type": media_type,
                    "filename": upload.name,
                    "model_path": resolved_model_path,
                    "confidence_threshold": conf,
                    **result,
                },
                status=status.HTTP_200_OK,
            )
        except ValueError as exc:
            return Response(
                {"error": {"code": "invalid_media", "message": str(exc), "details": None}},
                status=status.HTTP_400_BAD_REQUEST,
            )
        except RuntimeError as exc:
            return Response(
                {"error": {"code": "ml_dependency_missing", "message": str(exc), "details": None}},
                status=status.HTTP_500_INTERNAL_SERVER_ERROR,
            )
        except Exception as exc:
            return Response(
                {"error": {"code": "detection_failed", "message": f"Detection failed: {exc}", "details": None}},
                status=status.HTTP_500_INTERNAL_SERVER_ERROR,
            )
        finally:
            if tmp_path and os.path.exists(tmp_path):
                try:
                    os.remove(tmp_path)
                except OSError:
                    pass


class ViolenceClassificationView(APIView):
    """Upload an image/video and classify violence using the trained YOLOv8 classification model."""

    permission_classes = [AllowAny]
    authentication_classes = []
    parser_classes = [MultiPartParser, FormParser]
    throttle_scope = "detection"

    def post(self, request):
        upload = request.FILES.get("file")
        if not upload:
            return Response(
                {"error": {"code": "missing_file", "message": "Upload a file using the 'file' field.", "details": None}},
                status=status.HTTP_400_BAD_REQUEST,
            )

        suffix = Path(upload.name or "upload").suffix.lower()
        media_type = (request.data.get("media_type") or "").lower().strip()
        if not media_type:
            if suffix in {".mp4", ".avi", ".mov", ".mkv", ".webm"}:
                media_type = "video"
            else:
                media_type = "image"

        model_path = getattr(settings, "VIOLENCE_MODEL_PATH", str(Path(settings.BASE_DIR).parent / "ai" / "violence_yolov8_cls.pt"))
        threshold = float(getattr(settings, "VIOLENCE_THRESHOLD", 0.32))
        img_size = int(getattr(settings, "VIOLENCE_IMG_SIZE", 224))
        video_frames = int(getattr(settings, "VIOLENCE_VIDEO_FRAMES", 16))

        try:
            model, resolved_model_path = load_violence_model(str(model_path))
        except FileNotFoundError as exc:
            return Response(
                {"error": {"code": "model_not_found", "message": str(exc), "details": {"expected_path": str(model_path)}}},
                status=status.HTTP_400_BAD_REQUEST,
            )
        except RuntimeError as exc:
            return Response(
                {"error": {"code": "ml_dependency_missing", "message": str(exc), "details": None}},
                status=status.HTTP_500_INTERNAL_SERVER_ERROR,
            )

        tmp_path = None
        try:
            with tempfile.NamedTemporaryFile(delete=False, suffix=suffix or ".bin") as tmp:
                for chunk in upload.chunks():
                    tmp.write(chunk)
                tmp_path = tmp.name

            if media_type == "video":
                result = classify_video(model, tmp_path, threshold=threshold, size=img_size, frames=video_frames)
            else:
                result = classify_image(model, tmp_path, threshold=threshold, size=img_size)

            return Response(
                {
                    "ok": True,
                    "media_type": media_type,
                    "filename": upload.name,
                    "model_path": resolved_model_path,
                    **result,
                },
                status=status.HTTP_200_OK,
            )
        except ValueError as exc:
            return Response(
                {"error": {"code": "invalid_media", "message": str(exc), "details": None}},
                status=status.HTTP_400_BAD_REQUEST,
            )
        except RuntimeError as exc:
            return Response(
                {"error": {"code": "ml_dependency_missing", "message": str(exc), "details": None}},
                status=status.HTTP_500_INTERNAL_SERVER_ERROR,
            )
        except Exception as exc:
            return Response(
                {"error": {"code": "classification_failed", "message": f"Classification failed: {exc}", "details": None}},
                status=status.HTTP_500_INTERNAL_SERVER_ERROR,
            )
        finally:
            if tmp_path and os.path.exists(tmp_path):
                try:
                    os.remove(tmp_path)
                except OSError:
                    pass
