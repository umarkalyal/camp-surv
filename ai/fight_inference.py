import cv2
import numpy as np
from ultralytics import YOLO


def to_square(frame, size=224):
    """Pad to square so the classifier's crop does not cut off people at the edges."""
    h, w = frame.shape[:2]
    s = max(h, w)
    top, left = (s - h) // 2, (s - w) // 2
    frame = cv2.copyMakeBorder(frame, top, s - h - top, left, s - w - left,
                               cv2.BORDER_CONSTANT, value=(0, 0, 0))
    return cv2.resize(frame, (size, size), interpolation=cv2.INTER_AREA)


def sample_frames(video_path, n=16, size=224):
    """Uniformly sample up to n BGR frames from a video."""
    cap = cv2.VideoCapture(str(video_path))
    total = int(cap.get(cv2.CAP_PROP_FRAME_COUNT))
    frames = []
    if total > 0:
        for i in np.unique(np.linspace(0, total - 1, n).astype(int)):
            cap.set(cv2.CAP_PROP_POS_FRAMES, int(i))
            ok, frame = cap.read()
            if ok:
                frames.append(to_square(frame, size))
    cap.release()
    return frames


class FightClassifier:
    def __init__(self, weights, threshold=0.5, size=224):
        self.model = YOLO(weights)
        self.threshold = threshold
        self.size = size
        self.idx = next(k for k, v in self.model.names.items() if v == "Violence")

    def frame_probs(self, frames):
        """Violence probability for each square BGR frame."""
        results = self.model.predict(frames, imgsz=self.size, verbose=False)
        return [float(r.probs.data[self.idx]) for r in results]

    def predict_frames(self, raw_frames):
        """For live streams: pass a window of recent frames (about 16 over 2-5 s)."""
        probs = self.frame_probs([to_square(f, self.size) for f in raw_frames])
        return self._result(probs)

    def predict_video(self, path, n=16):
        frames = sample_frames(path, n, self.size)
        if not frames:
            raise ValueError(f"Could not read video: {path}")
        return self._result(self.frame_probs(frames))

    def _result(self, probs):
        score = float(np.mean(probs))
        violent = score >= self.threshold
        return {"label": "Violence" if violent else "NonViolence",
                "violence_score": score, "is_violent": violent}
