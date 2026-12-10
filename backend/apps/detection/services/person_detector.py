from __future__ import annotations

from .model_registry import get_yolo_model


def load_person_model(model_path: str):
    return get_yolo_model(
        model_path,
        not_found_message=(
            f"Person detection model not found at: {model_path}. "
            "Download yolov8n.pt into backend/models/ or set PERSON_MODEL_PATH in .env."
        ),
    )


def _extract_people(result) -> list[dict]:
    people: list[dict] = []
    names = getattr(result, "names", {}) or {}
    boxes = getattr(result, "boxes", None)
    if boxes is None:
        return people

    for box in boxes:
        cls_id = int(box.cls[0]) if box.cls is not None else -1
        # Safety: person-only endpoint should only return person class (COCO id 0)
        if cls_id != 0:
            continue
        conf = float(box.conf[0]) if box.conf is not None else 0.0
        xyxy = box.xyxy[0].tolist() if box.xyxy is not None else None
        if not xyxy or len(xyxy) != 4:
            continue
        x1, y1, x2, y2 = [float(v) for v in xyxy]
        track_id = int(box.id[0]) if getattr(box, "id", None) is not None else None
        people.append(
            {
                "track_id": track_id,
                "label": names.get(cls_id, "person"),
                "confidence": round(conf, 4),
                "class_id": cls_id,
                "bbox_xyxy": [round(x1, 2), round(y1, 2), round(x2, 2), round(y2, 2)],
                "centroid": [round((x1 + x2) / 2, 2), round((y1 + y2) / 2, 2)],
                "foot": [round((x1 + x2) / 2, 2), round(y2, 2)],
            }
        )
    return people


def detect_people_in_image(model, image_path: str, *, conf: float = 0.4) -> dict:
    results = model.predict(source=image_path, conf=conf, classes=[0], verbose=False)
    detections: list[dict] = []
    for r in results:
        detections.extend(_extract_people(r))

    max_conf = max((d["confidence"] for d in detections), default=0.0)
    return {
        "person_detected": len(detections) > 0,
        "person_count": len(detections),
        "max_confidence": round(max_conf, 4),
        "frames_analyzed": 1,
        "detections": detections,
        "total_detections": len(detections),
    }


def detect_people_in_video(model, video_path: str, *, conf: float = 0.4, sample_frames: int = 12) -> dict:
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

    detections: list[dict] = []
    analyzed = 0
    frame_no = 0
    max_people_in_frame = 0
    try:
        while True:
            ok, frame = cap.read()
            if not ok:
                break
            if frame_no in frame_indexes:
                analyzed += 1
                results = model.predict(source=frame, conf=conf, classes=[0], verbose=False)
                frame_people: list[dict] = []
                for r in results:
                    frame_people.extend(_extract_people(r))
                max_people_in_frame = max(max_people_in_frame, len(frame_people))
                for det in frame_people:
                    det["frame_index"] = frame_no
                    detections.append(det)
            frame_no += 1
    finally:
        cap.release()

    # Fallback when frame metadata is unreliable.
    if analyzed == 0:
        results = model.predict(source=video_path, conf=conf, classes=[0], verbose=False, stream=True, max_det=50)
        for idx, r in enumerate(results):
            analyzed += 1
            frame_people = _extract_people(r)
            max_people_in_frame = max(max_people_in_frame, len(frame_people))
            for det in frame_people:
                det["frame_index"] = idx
                detections.append(det)
            if analyzed >= sample_frames:
                break

    max_conf = max((d["confidence"] for d in detections), default=0.0)
    top = sorted(detections, key=lambda d: d.get("confidence", 0), reverse=True)[:50]
    return {
        "person_detected": len(detections) > 0,
        "person_count": max_people_in_frame,
        "max_confidence": round(max_conf, 4),
        "frames_analyzed": analyzed,
        "detections": top,
        "total_detections": len(detections),
    }
