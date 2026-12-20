#!/usr/bin/env python3

import time

import cv2

RTSP_URL = "rtsp://192.168.1.17:554/"
MAX_DISPLAY_WIDTH = 960
MAX_DISPLAY_HEIGHT = 540


def main() -> None:
    cap = cv2.VideoCapture(RTSP_URL, cv2.CAP_FFMPEG)
    cap.set(cv2.CAP_PROP_BUFFERSIZE, 1)

    if not cap.isOpened():
        raise SystemExit(f"Could not open RTSP stream: {RTSP_URL}")

    print(f"Stream opened: {RTSP_URL}")
    print("Press 'q' to quit.")

    cv2.namedWindow("iCam365 RTSP", cv2.WINDOW_NORMAL)

    last = time.time()
    frames = 0

    window_sized = False

    while True:
        ok, frame = cap.read()
        if not ok:
            print("Frame read failed")
            break

        frames += 1
        now = time.time()
        if now - last >= 1:
            fps = frames / (now - last)
            h, w = frame.shape[:2]
            print(f"fps={fps:.1f} frame={w}x{h}")
            frames = 0
            last = now

        display = frame
        h, w = frame.shape[:2]
        scale = min(MAX_DISPLAY_WIDTH / w, MAX_DISPLAY_HEIGHT / h, 1.0)
        display_w, display_h = w, h
        if scale < 1.0:
            display_w, display_h = int(w * scale), int(h * scale)
            display = cv2.resize(frame, (display_w, display_h), interpolation=cv2.INTER_AREA)

        if not window_sized:
            cv2.resizeWindow("iCam365 RTSP", display_w, display_h)
            window_sized = True

        cv2.imshow("iCam365 RTSP", display)
        if cv2.waitKey(1) & 0xFF == ord("q"):
            break

    cap.release()
    cv2.destroyAllWindows()


if __name__ == "__main__":
    main()
