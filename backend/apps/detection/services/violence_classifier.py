from __future__ import annotations

from pathlib import Path

from .model_registry import get_yolo_model


def load_violence_model(model_path: str):
    return get_yolo_model(
        model_path,
        not_found_message=(
            f"Violence classification model not found at: {model_path}. "
            "Place violence_yolov8_cls.pt in the ai/ folder or set VIOLENCE_MODEL_PATH in .env."
        ),
    )


def _to_square(frame, size: int = 224):
    import cv2

    h, w = frame.shape[:2]
    side = max(h, w)
    top = (side - h) // 2
    left = (side - w) // 2
    padded = cv2.copyMakeBorder(
        frame,
        top,
        side - h - top,
        left,
        side - w - left,
        cv2.BORDER_CONSTANT,
        value=(0, 0, 0),
    )
    return cv2.resize(padded, (size, size), interpolation=cv2.INTER_AREA)


def _sample_frames(video_path: str, count: int = 16, size: int = 224):
    import cv2
    import numpy as np

    cap = cv2.VideoCapture(str(video_path))
    total = int(cap.get(cv2.CAP_PROP_FRAME_COUNT) or 0)
    frames = []
    if total > 0:
        indexes = np.unique(np.linspace(0, total - 1, count).astype(int))
        for idx in indexes:
            cap.set(cv2.CAP_PROP_POS_FRAMES, int(idx))
            ok, frame = cap.read()
            if ok:
                frames.append(_to_square(frame, size))
    cap.release()
    return frames


def _violence_index(model) -> int:
    names = getattr(model, "names", {}) or {}
    for key, value in names.items():
        if str(value).lower() == "violence":
            return int(key)
    return 1 if len(names) > 1 else 0


def _predict_probs(model, frames, size: int = 224) -> list[float]:
    idx = _violence_index(model)
    results = model.predict(frames, imgsz=size, verbose=False)
    probs: list[float] = []
    for result in results:
        data = getattr(result, "probs", None)
        if data is None:
            probs.append(0.0)
            continue
        values = data.data
        probs.append(float(values[idx]))
    return probs


def _summarize_probs(probs: list[float], threshold: float) -> dict:
    import numpy as np

    score = float(np.mean(probs)) if probs else 0.0
    violent = score >= threshold
    return {
        "label": "Violence" if violent else "NonViolence",
        "violence_score": round(score, 4),
        "is_violent": violent,
        "threshold": threshold,
        "frames_analyzed": len(probs),
    }


def classify_image(model, image_path: str, *, threshold: float = 0.32, size: int = 224) -> dict:
    import cv2

    frame = cv2.imread(str(image_path))
    if frame is None:
        raise ValueError("Could not read uploaded image.")
    probs = _predict_probs(model, [_to_square(frame, size)], size=size)
    result = _summarize_probs(probs, threshold)
    result["frame_scores"] = [round(p, 4) for p in probs]
    return result


def classify_video(model, video_path: str, *, threshold: float = 0.32, size: int = 224, frames: int = 16) -> dict:
    sampled = _sample_frames(video_path, count=frames, size=size)
    if not sampled:
        raise ValueError("Could not read video frames from the uploaded file.")
    probs = _predict_probs(model, sampled, size=size)
    result = _summarize_probs(probs, threshold)
    result["frame_scores"] = [round(p, 4) for p in probs]
    return result
