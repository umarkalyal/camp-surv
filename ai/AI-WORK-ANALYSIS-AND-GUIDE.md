# AI Folder — Analysis, Guide, Quality & Results

> Scope: everything inside `ai/` **except** `contextual-notebooks/` (intentionally excluded as requested).  
> Purpose: explain what was built, what each file is, how it was trained, what results were obtained, what is good/risky, and how to use it in Campus Sentinel.

---

## 1) Quick summary (what you actually built)

You trained a **YOLOv8 image-classification model** (`yolov8m-cls`) to classify video violence.

- **Task:** `Violence` vs `NonViolence` (binary classification)
- **Dataset:** Real Life Violence Situations Dataset (Kaggle, `mohamedmustafa/real-life-violence-situations-dataset`)
- **Method:** sample 16 frames per video -> train YOLOv8 classifier on those frames -> for a video, average violence probability across sampled frames -> compare with threshold.
- **Main output model:** `violence_yolov8_cls.pt`
- **Test result (from config):** accuracy **97.65%**, AUC **0.9975**, threshold **0.32**

**Important:** This is a **classifier** (returns class probabilities), **not** an object-detection model (no bounding boxes). That affects backend integration (see section 8).

---

## 2) Files in `ai/` (except `contextual-notebooks/`)

| File / folder | Size | What it is | Important? |
|---|---:|---|---|
| `campus-sentinel-yolov8-violence.ipynb` | ~1.0 MB | Main training notebook (Kaggle). Contains config, preprocessing, frame extraction, training, evaluation, export. | **Yes (main source)** |
| `fight_inference.py` | 2.2 KB | Reusable inference helper written by the notebook (`%%writefile`). Loads model, samples frames, returns violence score/label. | **Yes (for integration)** |
| `violence_yolov8_cls.pt` | 31 MB | Exported/best trained classifier weights (copy of best.pt). This is the model to use. | **Yes (deploy this)** |
| `yolov8m-cls.pt` | 33 MB | Base pretrained YOLOv8m-cls weights downloaded by Ultralytics (starting point for training). | Useful reference only |
| `violence_config.json` | 221 B | Small config produced after evaluation: weights name, image size, frames, threshold, classes, test metrics. | **Yes** |
| `splits.csv` | 276 KB | Video-level train/val/test split record (1986 videos total). Prevents guessing which video went where. | Yes (reproducibility) |
| `runs/violence_cls/` | ~1.7 MB (+weights) | Ultralytics training run artifacts (logs, plots, confusion matrices, sample batches, weights). | Yes (evidence/results) |
| `runs/violence_cls/weights/best.pt` | 31 MB | Best checkpoint from training (same model as exported). | Yes |
| `runs/violence_cls/weights/last.pt` | 31 MB | Last-epoch checkpoint. | Optional backup |
| `runs/violence_cls/results.csv` | 1.3 KB | Per-epoch training metrics. | Yes (results) |
| `runs/violence_cls/args.yaml` | 1.7 KB | Exact Ultralytics training arguments used. | Yes (reproducibility) |
| `runs/violence_cls/results.png` | 158 KB | Training curves plot. | Yes |
| `runs/violence_cls/confusion_matrix.png` | 99 KB | Confusion matrix (validation/test artifact from Ultralytics run). | Yes |
| `runs/violence_cls/confusion_matrix_normalized.png` | 102 KB | Normalized confusion matrix. | Yes |
| `runs/violence_cls/train_batch*.jpg` | ~120-134 KB | Sample training batches. | Useful sanity check |
| `runs/violence_cls/val_batch*_labels.jpg` / `val_batch*_pred.jpg` | ~140-163 KB | Validation batch ground truth vs predictions. | Useful sanity check |
| `campus_sentinel_violence_runs.zip` | 58 MB | Zipped run/export bundle for download from Kaggle. | Archive/backup |
| `__pycache__/fight_inference.cpython-313.pyc` | small | Python bytecode cache generated when `fight_inference.py` was imported. | Not needed (can ignore/delete) |

### Not analyzed (excluded by request)
- `contextual-notebooks/` — excluded.

---

## 3) What the notebook does (step-by-step guide)

Notebook: `campus-sentinel-yolov8-violence.ipynb`

### Cell 0 (markdown) — Intent
- Trains YOLOv8 classification on Real Life Violence Situations dataset.
- Notes dataset has **video-level labels only (no boxes)**, so it trains `yolov8-cls` on sampled frames.
- Output is Violence/NonViolence + confidence, **not bounding boxes**.

### Cell 1 — Install
```python
!pip install -q ultralytics
```

### Cell 3 — Config
```python
MODEL = "yolov8m-cls.pt"
IMG_SIZE = 224
FRAMES_PER_VIDEO = 16
EPOCHS = 50
BATCH = 64
CLASSES = ["NonViolence", "Violence"]
SEED = 42
```
- Uses Kaggle paths: `/kaggle/input` for dataset, `/kaggle/working` for outputs, `/kaggle/temp/frames` for extracted frames.
- Sets random seeds and selects GPU if available.

### Cell 5 — `fight_inference.py` (shared preprocessing/inference)
This is a good practice: same preprocessing used for training and inference.

What it does:
- `to_square(frame, size=224)`: pads frame to square (black borders) then resizes. This avoids cropping people at edges.
- `sample_frames(video_path, n=16, size=224)`: uniformly samples `n` frames from video using OpenCV.
- `FightClassifier`:
  - loads YOLO classifier (`YOLO(weights)`)
  - finds class index for `"Violence"`
  - `frame_probs()` gets violence probability per frame (`r.probs.data[idx]`)
  - `predict_video()` averages frame probabilities
  - `predict_frames()` supports live-stream frame windows
  - returns `{label, violence_score, is_violent}`

### Cell 8 — Dataset discovery + dedupe + split
- Finds dataset root containing `Violence/` and `NonViolence/` under `/kaggle/input`.
- Handles nested copy issue by picking shortest matching root.
- Reads videos (`.mp4/.avi/.mov/.mkv`).
- **Deduplicates exact duplicates** using MD5 hash of file bytes.
- Splits by **video** (not by frame):
  - train 70%
  - val 15%
  - test 15%
  - stratified by label
- Saves split mapping to `splits.csv`.

**This is a strong quality point** (prevents frame leakage).

### Cell 10 — Frame extraction
- Deletes old temp frame folder.
- For each split/video, samples 16 frames and saves them as JPG images into:
  ```text
  /kaggle/temp/frames/{train|val|test}/{NonViolence|Violence}/{videoname}_{i:02d}.jpg
  ```
- Prints unreadable video count and class image counts.

This converts video dataset into an image-classification dataset for YOLOv8-cls.

### Cell 13 — Training
```python
model = YOLO("yolov8m-cls.pt")
model.train(
    data=str(DATA), epochs=50, imgsz=224, batch=64, device=DEVICE,
    patience=10, optimizer="AdamW", lr0=3e-4, cos_lr=True,
    dropout=0.3, ...
    # augmentation for CCTV-like conditions
)
```
- Uses pretrained YOLOv8m classification weights.
- Augmentations: HSV, degrees, translate, scale, fliplr, erasing, randaugment.
- Copies best weights to `/kaggle/working/violence_yolov8_cls.pt`.

### Cell 16 — Video-level evaluation (proper)
This is another strong point.
- Loads exported best model via `FightClassifier`.
- Scores videos by averaging per-frame violence probabilities.
- Chooses threshold on **validation set** (max F1 over thresholds 0.20..0.80).
- Evaluates on **test set** with classification report, confusion matrix, ROC/AUC.

### Cell 18/19 — Demo + export config
- Runs sample predictions for one random Violence and one random NonViolence test video.
- Writes `violence_config.json` with threshold + metrics.
- Zips run folder.

### Cell 21 — Download zip
Creates `all_files.zip` for Kaggle download.

### Cell 22 (markdown) — Backend integration note
Suggests using `FightClassifier` and notes classifier returns `probs` (not `boxes`).

---

## 4) Training config (actual)

From `runs/violence_cls/args.yaml`:

- Task/mode: `classify`, `train`
- Base model: `yolov8m-cls.pt` (pretrained)
- Data: `/kaggle/temp/frames` (extracted frame images)
- Epochs: 50 (patience 10, early behavior visible)
- Image size: 224
- Batch: 64
- Device: GPU (`0`)
- Optimizer: AdamW
- LR: `lr0=0.0003`, cosine LR on
- Dropout: 0.3
- Weight decay: 0.05
- Augmentations: hsv_h/s/v, degrees=10, translate=0.1, scale=0.4, fliplr=0.5, erasing=0.3, auto_augment=randaugment
- Seed: 42

---

## 5) Dataset / split (actual)

From `splits.csv`:

- Total videos: **1986**
- Classes: **Violence = 992**, **NonViolence = 994** (balanced)
- Split:
  - Train: **1390**
  - Val: **298**
  - Test: **298**

Split is by **video** (good). Exact duplicate videos were removed by MD5 before splitting.

---

## 6) Results (actual)

### From `violence_config.json` (final exported summary)
- **Test accuracy:** `0.9765100671140939` (**97.65%**)
- **Test AUC:** `0.9974775910995` (**0.9975**)
- **Chosen threshold:** `0.32` (selected on validation set by F1)
- **Frames per video:** 16
- **Image size:** 224

### From `runs/violence_cls/results.csv` (training log)
- Epochs logged: **17** (out of 50 max; early stopping/patience setup)
- Best validation top1 in log: **epoch 7 = 0.97945** (97.945%) with val loss 0.10855
- Last logged epoch (17): top1 0.9742, val loss 0.16016

Interpretation:
- Training learned quickly and reached strong validation accuracy.
- Some val-loss fluctuation after best epoch (normal-ish with small val set / augmentation / frame-level training), but overall performance is strong.

### Artifacts confirming training/evaluation
- `runs/violence_cls/results.png` (curves)
- `runs/violence_cls/confusion_matrix.png` and normalized version
- validation batch label/pred images
- saved `best.pt` / `last.pt`

---

## 7) Quality assessment (honest)

## What is good
- **Correct high-level approach for this dataset** (video-level labels -> frame classification).
- **Video-level split** (prevents frame leakage) — very important.
- **Duplicate removal** by MD5.
- **Shared preprocessing/inference module** (`fight_inference.py`) — good engineering practice.
- **Threshold tuned on validation set**, not guessed.
- **Video-level evaluation** (averaging frame probs) matches real inference use.
- **Balanced dataset** and solid metrics.
- **Config exported** (`violence_config.json`) for deployment.
- Uses augmentations suitable for CCTV variability.

## What is risky / needs care
- **Model type mismatch with your current backend fight endpoint:**
  - This model is YOLOv8 **classifier** (`probs`).
  - Your current `backend/apps/detection/views.py` expects **detection boxes** (`result.boxes`) and treats detections as fight/violence.
  - So you **cannot just drop this `.pt` into `FIGHT_MODEL_PATH`** without code changes.
- **Frame sampling is simple (uniform 16 frames):** good baseline, but may miss short violence moments in long videos.
- **Frame-level training vs video-level inference:** evaluation is done at video level (good), but training is on extracted frames as independent images; labels are inherited from video. This is common, but can add noise.
- **Kaggle-specific paths** in notebook (`/kaggle/input`, `/kaggle/working`) — needs small edits for local/Colab.
- **No explicit "person/fight localization"**: it says "violence in clip", not where/who.
- **Security/privacy/false-positive risk**: 97.6% test accuracy is good, but real CCTV/domain shift can reduce performance.

## Small cleanup issues
- `__pycache__/` is not needed in repo.
- `campus_sentinel_violence_runs.zip` is large (58 MB) and duplicates artifacts already present.
- Two model weight files exist (`violence_yolov8_cls.pt` and `runs/.../best.pt`) — same purpose (fine, but redundant).

---

## 8) How to use this in Campus Sentinel (important)

## A. What works directly
- `fight_inference.py` can be used as a standalone classifier:
  - `predict_video(path)` for uploaded video
  - `predict_frames(frames_window)` for live camera frame window

## B. What does NOT work directly
Your current backend fight endpoint (`backend/apps/detection/views.py`) is written for **YOLO detection** outputs (`boxes`, labels, bbox coordinates).  
This trained model is **classification** (`probs`) and will not produce boxes.

## C. Integration options

### Option 1 (fastest, recommended for this model)
Add a **new classifier-based endpoint/service** for violence (clip/window classification), e.g.:
- `POST /api/detection/violence/` (video/image-window classification)
- use `FightClassifier` from `ai/fight_inference.py` (or copy logic into backend service)

Input: video (or frame window)  
Output: `label`, `violence_score`, `is_violent`, `threshold`

### Option 2 (adapt existing fight endpoint)
Modify `backend/apps/detection/views.py` to support both:
- detection models (`boxes`) -> current behavior
- classification models (`probs`) -> use violence probability/threshold

This needs careful code changes because current logic assumes detections/boxes.

### Option 3 (for dashboard boxes like person detection)
Keep using YOLOv8 person detector for boxes (Feature 4).  
Use this violence classifier only as **violence score/alert** (no fight box), or combine:
- YOLO person detector for visible boxes
- violence classifier for "violence: yes/no + score"

This is the most practical campus-dashboard setup.

---

## 9) How to rerun training (Kaggle)

1. Open `campus-sentinel-yolov8-violence.ipynb` in Kaggle.
2. Add dataset input: `mohamedmustafa/real-life-violence-situations-dataset`.
3. Enable **GPU** and **Internet**.
4. Run all cells.
5. Download outputs:
   - `violence_yolov8_cls.pt`
   - `violence_config.json`
   - `fight_inference.py`
   - (optional) `runs/` zip

### To rerun locally (needs edits)
- Change dataset path from `/kaggle/input/...` to local path.
- Change `WORK`/`DATA` output paths.
- Install deps (`ultralytics`, `opencv-python`, `torch`, `sklearn`, `pandas`, etc.).
- GPU recommended.

---

## 10) Recommended next steps (for this project)

1. **Do not plug this `.pt` into current box-based fight detector without code change.**
2. Add a classifier service/endpoint using `fight_inference.py` logic (video/window score).
3. For "LinkedIn-style dashboard":
   - use **person YOLO** for bounding boxes/count (already integrated)
   - overlay **violence score/status** from this classifier on camera/video window
4. If you want fight *bounding boxes*, you need a different dataset + YOLO detection training (bbox labels).
5. Clean repo artifacts (`__pycache__`, maybe zip) if not needed.

---

## 11) One-line status

**You built a good violence *classification* model (97.65% acc, 0.9975 AUC) with a clean notebook/inference pipeline; it’s usable for violence scoring, but it’s not a drop-in replacement for your current box-based fight detection endpoint.**
