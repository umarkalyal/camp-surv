#!/usr/bin/env python3

import argparse
import sys
import time
from collections import deque
from pathlib import Path

import cv2
from ultralytics import YOLO

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "ai"))

from fight_inference import FightClassifier  # noqa: E402


def parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser(description="RTSP live demo: person detection + violence classification")
    parser.add_argument("--rtsp", default="rtsp://192.168.1.17:554/", help="RTSP stream URL")
    parser.add_argument("--person-model", default=str(ROOT / "backend/models/yolov8n.pt"), help="Path to YOLO person detection model")
    parser.add_argument("--violence-model", default=str(ROOT / "ai/violence_yolov8_cls.pt"), help="Path to YOLO violence classification model")
    parser.add_argument("--person-conf", type=float, default=0.40, help="Person detection confidence threshold")
    parser.add_argument("--violence-threshold", type=float, default=0.32, help="Violence classification threshold")
    parser.add_argument("--person-every", type=int, default=3, help="Run person detection every N frames")
    parser.add_argument("--violence-every", type=float, default=2.0, help="Run violence classification every N seconds")
    parser.add_argument("--violence-window", type=int, default=16, help="Number of recent frames to use for violence classification")
    parser.add_argument("--max-width", type=int, default=960, help="Max display width")
    parser.add_argument("--max-height", type=int, default=540, help="Max display height")
    return parser.parse_args()


def load_models(args: argparse.Namespace):
    person_path = Path(args.person_model)
    violence_path = Path(args.violence_model)

    if not person_path.exists():
        raise SystemExit(f"Person model not found: {person_path}")
    if not violence_path.exists():
        raise SystemExit(f"Violence model not found: {violence_path}")

    print(f"Loading person model: {person_path}")
    person_model = YOLO(str(person_path))

    print(f"Loading violence model: {violence_path}")
    violence_model = FightClassifier(str(violence_path), threshold=args.violence_threshold, size=224)

    return person_model, violence_model


def draw_label(img, text: str, origin: tuple[int, int], bg_color: tuple[int, int, int]) -> None:
    font = cv2.FONT_HERSHEY_SIMPLEX
    scale = 0.7
    thickness = 2
    (tw, th), baseline = cv2.getTextSize(text, font, scale, thickness)
    x, y = origin
    cv2.rectangle(img, (x, y - th - baseline - 6), (x + tw + 6, y + 4), bg_color, -1)
    cv2.putText(img, text, (x + 3, y - 3), font, scale, (255, 255, 255), thickness, cv2.LINE_AA)


def main() -> None:
    args = parse_args()
    person_model, violence_model = load_models(args)

    cap = cv2.VideoCapture(args.rtsp, cv2.CAP_FFMPEG)
    cap.set(cv2.CAP_PROP_BUFFERSIZE, 1)
    if not cap.isOpened():
        raise SystemExit(f"Could not open RTSP stream: {args.rtsp}")

    print(f"Stream opened: {args.rtsp}")
    print("Press 'q' to quit.")

    cv2.namedWindow("Campus Sentinel - RTSP Demo", cv2.WINDOW_NORMAL)

    frame_count = 0
    fps_frames = 0
    fps_last = time.time()
    fps_value = 0.0

    last_person_boxes = []
    person_count = 0
    violence_result = {"label": "NonViolence", "violence_score": 0.0, "is_violent": False}
    last_violence_run = 0.0
    violence_buffer: deque = deque(maxlen=max(args.violence_window, 1))
    window_sized = False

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

        # Keep a rolling buffer for violence classification.
        violence_buffer.append(frame.copy())

        # Person detection (sampled).
        if frame_count % max(args.person_every, 1) == 0:
            results = person_model.predict(frame, classes=[0], conf=args.person_conf, verbose=False)
            boxes = []
            if results:
                r = results[0]
                if r.boxes is not None:
                    for box in r.boxes:
                        x1, y1, x2, y2 = [float(v) for v in box.xyxy[0].tolist()]
                        conf = float(box.conf[0]) if box.conf is not None else 0.0
                        boxes.append({"bbox": [int(x1), int(y1), int(x2), int(y2)], "conf": conf})
            last_person_boxes = boxes
            person_count = len(boxes)

        # Violence classification (time-based).
        if len(violence_buffer) >= min(4, args.violence_window) and (now - last_violence_run) >= args.violence_every:
            try:
                violence_result = violence_model.predict_frames(list(violence_buffer))
            except Exception as exc:
                print(f"Violence prediction error: {exc}")
            last_violence_run = now

        display = frame.copy()

        for det in last_person_boxes:
            x1, y1, x2, y2 = det["bbox"]
            conf = det["conf"]
            cv2.rectangle(display, (x1, y1), (x2, y2), (66, 135, 245), 2)
            cv2.putText(
                display,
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

        draw_label(display, f"Persons: {person_count}", (10, 35), (40, 40, 40))
        draw_label(display, f"{violence_label} ({violence_score:.2f})", (10, 70), violence_color)
        draw_label(display, f"FPS: {fps_value:.1f}", (10, 105), (40, 40, 40))

        h, w = display.shape[:2]
        scale = min(args.max_width / w, args.max_height / h, 1.0)
        display_w, display_h = w, h
        if scale < 1.0:
            display_w, display_h = int(w * scale), int(h * scale)
            display = cv2.resize(display, (display_w, display_h), interpolation=cv2.INTER_AREA)

        if not window_sized:
            cv2.resizeWindow("Campus Sentinel - RTSP Demo", display_w, display_h)
            window_sized = True

        cv2.imshow("Campus Sentinel - RTSP Demo", display)
        key = cv2.waitKey(1) & 0xFF
        if key == ord("q"):
            break

    cap.release()
    cv2.destroyAllWindows()


if __name__ == "__main__":
    main()
