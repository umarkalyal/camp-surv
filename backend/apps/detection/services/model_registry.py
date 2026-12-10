from __future__ import annotations

from pathlib import Path

from django.conf import settings

_MODELS: dict[str, object] = {}


def resolve_model_path(model_path: str) -> Path:
    path = Path(model_path)
    if not path.is_absolute():
        path = Path(settings.BASE_DIR) / path
    return path.resolve()


def get_yolo_model(model_path: str, *, not_found_message: str | None = None):
    """Load and cache a YOLO model by path.

    Accepts an absolute path, a path relative to BASE_DIR, or a bare Ultralytics
    model name like 'yolov8n.pt' (which Ultralytics may auto-download).
    """
    raw = str(model_path).strip()
    path = resolve_model_path(raw)
    is_bare_name = Path(raw).name == raw

    if path.exists():
        load_target = str(path)
        cache_key = str(path)
    elif is_bare_name:
        # Allow Ultralytics to resolve/download known model names (e.g. yolov8n.pt).
        load_target = raw
        cache_key = raw
    else:
        msg = not_found_message or f"Model not found at: {path}"
        raise FileNotFoundError(msg)

    model = _MODELS.get(cache_key)
    if model is None:
        try:
            from ultralytics import YOLO  # type: ignore
        except ImportError as exc:
            raise RuntimeError(
                "ultralytics is not installed. Install ML deps: pip install ultralytics opencv-python numpy"
            ) from exc
        model = YOLO(load_target)
        _MODELS[cache_key] = model
    return model, cache_key
