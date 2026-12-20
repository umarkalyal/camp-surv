from __future__ import annotations

import time
from collections import deque
from dataclasses import dataclass
from pathlib import Path

import cv2
from django.conf import settings
from django.utils import timezone

from apps.alerts.services import create_alerts_for_incident
from apps.cameras.models import Camera
from apps.detection.services.person_detector import load_person_model
from apps.detection.services.violence_classifier import load_violence_model
from apps.incidents.models import Incident
from apps.detection.services.frame_store import write_frame


@dataclass
class StreamInferenceOptions:
    source: str
    camera: Camera | None = None
    display: bool = True
    person_conf: float = 0.40
    person_every: int = 3
    violence_every_seconds: float = 2.0
    violence_window: int = 16
    violence_threshold: float = 0.32
    violence_img_size: int = 224
    create_incidents: bool = True
    incident_cooldown_seconds: int = 30
    max_display_width: int = 960
    max_display_height: int = 540


def _draw_label(img, text: str, origin: tuple[int, int], bg_color: tuple[int, int, int]) -> None:
    font = cv2.FONT_HERSHEY_SIMPLEX
    scale = 0.7
    thickness = 2
    (tw, th), baseline = cv2.getTextSize(text, font, scale, thickness)
    x, y = origin
    cv2.rectangle(img, (x, y - th - baseline - 6), (x + tw + 6, y + 4), bg_color, -1)
    cv2.putText(img, text, (x + 3, y - 3), font, scale, (255, 255, 255), thickness, cv2.LINE_AA)


def _load_violence_classifier(options: StreamInferenceOptions):
    import sys

    model_path = getattr(settings, "VIOLENCE_MODEL_PATH", str(Path(settings.BASE_DIR).parent / "ai" / "violence_yolov8_cls.pt"))
    model, resolved = load_violence_model(str(model_path))

    ai_dir = Path(settings.BASE_DIR).parent / "ai"
    if str(ai_dir) not in sys.path:
        sys.path.insert(0, str(ai_dir))
    from fight_inference import FightClassifier  # type: ignore

    classifier = FightClassifier.__new__(FightClassifier)
    classifier.model = model
    classifier.threshold = options.violence_threshold
    classifier.size = options.violence_img_size
    classifier.idx = next(k for k, v in classifier.model.names.items() if str(v).lower() == "violence")
    return classifier, resolved


def run_camera_inference(options: StreamInferenceOptions) -> None:
    person_model_path = getattr(settings, "PERSON_MODEL_PATH", str(Path(settings.BASE_DIR) / "models" / "yolov8n.pt"))
    person_model, person_resolved = load_person_model(str(person_model_path))
    violence_classifier, violence_resolved = _load_violence_classifier(options)

    cap = cv2.VideoCapture(options.source, cv2.CAP_FFMPEG)
    cap.set(cv2.CAP_PROP_BUFFERSIZE, 1)
    if not cap.isOpened():
        raise RuntimeError(f"Could not open stream: {options.source}")

    print(f"Stream opened: {options.source}")
    print(f"Person model: {person_resolved}")
    print(f"Violence model: {violence_resolved}")
    if options.display:
        print("Press 'q' to quit.")
        cv2.namedWindow("Campus Sentinel - Live Inference", cv2.WINDOW_NORMAL)

    frame_count = 0
    fps_frames = 0
    fps_last = time.time()
    fps_value = 0.0
    last_person_boxes: list[dict] = []
    person_count = 0
    violence_result = {"label": "NonViolence", "violence_score": 0.0, "is_violent": False}
    last_violence_run = 0.0
    last_incident_at = 0.0
    violence_buffer: deque = deque(maxlen=max(options.violence_window, 1))
    window_sized = False

    if options.camera:
        options.camera.status = Camera.Status.ACTIVE
        options.camera.last_heartbeat_at = timezone.now()
        options.camera.save(update_fields=["status", "last_heartbeat_at", "updated_at"])

    try:
        while True:
            ok, frame = cap.read()
            if not ok:
                print("Frame read failed")
                break

            frame_count += 1
            fps_frames += 1
            now = time.time()
            if now - fps_last >= 1:
                fps_value = fps_frames / (now - fps_last)
                fps_frames = 0
                fps_last = now

            violence_buffer.append(frame.copy())

            if frame_count % max(options.person_every, 1) == 0:
                results = person_model.predict(frame, classes=[0], conf=options.person_conf, verbose=False)
                boxes: list[dict] = []
                if results:
                    r = results[0]
                    if r.boxes is not None:
                        for box in r.boxes:
                            x1, y1, x2, y2 = [float(v) for v in box.xyxy[0].tolist()]
                            conf = float(box.conf[0]) if box.conf is not None else 0.0
                            boxes.append({"bbox": [int(x1), int(y1), int(x2), int(y2)], "conf": conf})
                last_person_boxes = boxes
                person_count = len(boxes)

            if len(violence_buffer) >= min(4, options.violence_window) and (now - last_violence_run) >= options.violence_every_seconds:
                try:
                    violence_result = violence_classifier.predict_frames(list(violence_buffer))
                except Exception as exc:
                    print(f"Violence prediction error: {exc}")
                last_violence_run = now

                if (
                    options.create_incidents
                    and options.camera
                    and violence_result.get("is_violent")
                    and (now - last_incident_at) >= options.incident_cooldown_seconds
                ):
                    incident = Incident.objects.create(
                        camera=options.camera,
                        type=Incident.Type.VIOLENCE,
                        severity=Incident.Severity.HIGH,
                        status=Incident.Status.OPEN,
                        description="Violence detected from live camera stream.",
                        confidence=float(violence_result.get("violence_score", 0.0)),
                        metadata={
                            "source": options.source,
                            "label": violence_result.get("label"),
                            "violence_score": violence_result.get("violence_score"),
                            "person_count": person_count,
                            "model_person": person_resolved,
                            "model_violence": violence_resolved,
                        },
                    )
                    create_alerts_for_incident(incident)
                    last_incident_at = now
                    print(f"Incident created: #{incident.pk} score={incident.confidence}")

            if options.camera and frame_count % 30 == 0:
                options.camera.last_heartbeat_at = timezone.now()
                options.camera.status = Camera.Status.ACTIVE
                options.camera.save(update_fields=["status", "last_heartbeat_at", "updated_at"])

            annotated = frame.copy()
            for det in last_person_boxes:
                x1, y1, x2, y2 = det["bbox"]
                conf = det["conf"]
                cv2.rectangle(annotated, (x1, y1), (x2, y2), (66, 135, 245), 2)
                cv2.putText(
                    annotated,
                    f"person {conf:.2f}",
                    (x1, max(20, y1 - 8)),
                    cv2.FONT_HERSHEY_SIMPLEX,
                    0.55,
                    (66, 135, 245),
                    2,
                    cv2.LINE_AA,
                )

            violence_label = violence_result.get("label", "NonViolence")
            violence_score = float(violence_result.get("violence_score", 0.0))
            is_violent = bool(violence_result.get("is_violent", False))
            violence_color = (0, 0, 220) if is_violent else (0, 160, 0)
            _draw_label(annotated, f"Persons: {person_count}", (10, 35), (40, 40, 40))
            _draw_label(annotated, f"{violence_label} ({violence_score:.2f})", (10, 70), violence_color)
            _draw_label(annotated, f"FPS: {fps_value:.1f}", (10, 105), (40, 40, 40))

            # Publish latest annotated frame for the app's MJPEG endpoint.
            if options.camera:
                ok_jpg, buf = cv2.imencode(".jpg", annotated, [int(cv2.IMWRITE_JPEG_QUALITY), 75])
                if ok_jpg:
                    try:
                        write_frame(options.camera.id, buf.tobytes())
                    except Exception:
                        pass

            if options.display:
                display = annotated
                h, w = display.shape[:2]
                scale = min(options.max_display_width / w, options.max_display_height / h, 1.0)
                display_w, display_h = w, h
                if scale < 1.0:
                    display_w, display_h = int(w * scale), int(h * scale)
                    display = cv2.resize(display, (display_w, display_h), interpolation=cv2.INTER_AREA)
                if not window_sized:
                    cv2.resizeWindow("Campus Sentinel - Live Inference", display_w, display_h)
                    window_sized = True

                cv2.imshow("Campus Sentinel - Live Inference", display)
                if cv2.waitKey(1) & 0xFF == ord("q"):
                    break
            else:
                # Headless mode: keep loop alive; print periodic status.
                if frame_count % 60 == 0:
                    print(
                        f"frame={frame_count} fps={fps_value:.1f} persons={person_count} "
                        f"violence={violence_result.get('label')} score={float(violence_result.get('violence_score', 0.0)):.2f}"
                    )
    finally:
        cap.release()
        if options.display:
            cv2.destroyAllWindows()
        if options.camera:
            options.camera.last_heartbeat_at = timezone.now()
            options.camera.status = Camera.Status.INACTIVE
            options.camera.save(update_fields=["status", "last_heartbeat_at", "updated_at"])
