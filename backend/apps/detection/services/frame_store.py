from __future__ import annotations

import os
from pathlib import Path

from django.conf import settings


def frame_path(camera_id: int) -> Path:
    base = Path(getattr(settings, "LIVE_FRAME_DIR", "/tmp/campus_sentinel"))
    base.mkdir(parents=True, exist_ok=True)
    return base / f"camera_{camera_id}.jpg"


def write_frame(camera_id: int, jpg_bytes: bytes) -> None:
    path = frame_path(camera_id)
    tmp = path.with_suffix(".tmp")
    tmp.write_bytes(jpg_bytes)
    os.replace(tmp, path)


def read_frame(camera_id: int) -> bytes | None:
    path = frame_path(camera_id)
    if not path.exists():
        return None
    try:
        return path.read_bytes()
    except OSError:
        return None
