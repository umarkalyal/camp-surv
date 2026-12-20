# Violence Dataset Training Notebook — Analysis + Prompt/Spec

## Purpose
Use this document to give context to a strong AI coding model so it can generate a **clean, runnable training notebook** for this FYP.

This is based on analysis of all notebooks in `ai/`:
- `ai/real-time-violence-detection-mobilenet-bi-lstm.ipynb`
- `ai/voilence-detection-code.ipynb`
- `ai/yolov8.ipynb`
- `ai/final-version.ipynb`

---

## 1) Notebook analysis (what exists)

### A. `real-time-violence-detection-mobilenet-bi-lstm.ipynb` (and duplicate `voilence-detection-code.ipynb`)
**Task:** Video violence classification (clip/sequence -> Violence or NonViolence)  
**Dataset:** Real Life Violence Situations Dataset (Kaggle)
- `../input/real-life-violence-situations-dataset/Real Life Violence Dataset/Violence`
- `../input/real-life-violence-situations-dataset/Real Life Violence Dataset/NonViolence`

**Preprocessing:**
- `IMAGE_HEIGHT=64`, `IMAGE_WIDTH=64`, `SEQUENCE_LENGTH=16`
- Uniform frame sampling across video (`skip_frames_window = max(video_frames_count/SEQUENCE_LENGTH,1)`)
- Resize frame to 64x64, normalize `/255`
- Keep only videos with exactly `SEQUENCE_LENGTH` extracted frames
- Saves `features.npy`, `labels.npy`, `video_files_paths.npy`

**Model/training:**
- MobileNetV2 backbone (ImageNet) wrapped in `TimeDistributed`
- `Flatten` + Bidirectional LSTM(32) + dense layers + `softmax(2)`
- Labels one-hot encoded (`to_categorical`)
- Loss: `categorical_crossentropy`, optimizer: `sgd`
- Split: 90/10 test, validation via `validation_split=0.2`
- Epochs 50, batch 8, EarlyStopping + ReduceLROnPlateau

**Evaluation/inference:**
- Accuracy/loss plots, confusion matrix, classification report
- Frame-by-frame video prediction and whole-video prediction

**Limitations:**
- Small input (64x64) may lose detail
- Loads full dataset into memory
- No frame cache during extraction
- Minor naming/quality issues (`MoBiLSTM_model` vs `MobBiLSTM_model_history` etc.)

### B. `final-version.ipynb` (best reference)
**Task:** Same violence classification, improved pipeline + model comparison.

**Preprocessing/training improvements:**
- Configurable `IMG_SIZE=128`, `SEQ_LEN=12`, `BATCH_SIZE=16`, `EPOCHS=15`
- Frame extraction with caching to `.npy` (`/kaggle/working/frame_cache`)
- Handles corrupted videos and failed frames (black frame fallback)
- Normalizes to float32 and forces exact shape
- Uses `tf.data.Dataset.from_generator` + prefetch
- Mixed precision (`mixed_float16`) and XLA enabled
- Models compared: `VGG16 + BiLSTM` and `MobileNetV2 + BiLSTM`
- Binary output (`sigmoid(1)`), `binary_crossentropy`, Adam `1e-4`
- Saves best model as `.keras`

**Extra:**
- End section loads pretrained `YOLOv8n` (`yolov8n.pt`) for a rough "severity" demo by counting non-person objects as "weapons".  
  **Important:** this is NOT YOLO training and not a real weapon detector.

**Limitations:**
- Kaggle-only hardcoded paths
- Some cell-order/rough edges (e.g., `CACHE_DIR` used before defined in early cell)
- Contains comparison code that assumes variables exist in order

### C. `yolov8.ipynb`
**Task:** Not training. Only installs Ultralytics and runs pretrained YOLO on a sample violence video. Not useful for training.

---

## 2) What model should be trained (important)

The dataset used by these notebooks is a **video classification dataset** (folder per class, videos only). It is suitable for:

### Option A — Recommended (matches dataset as-is)
Train a **video violence classifier** (CNN + BiLSTM / sequence model).
- Input: sequence of sampled frames from a video
- Output: Violence / NonViolence (+ confidence)
- Model format: `.keras` / `.h5`
- Good for: clip-level violence decision

### Option B — YOLO fight detection model (`.pt`) (different dataset requirement)
Train a **YOLO object/action-detection style model** for fight/violence bounding boxes.
- Requires: YOLO-format dataset (`images/`, `labels/`, `data.yaml`) with bounding boxes
- The Real Life Violence Situations folder dataset is **NOT enough by itself** for YOLO bbox training
- You would need to extract frames and label boxes (Roboflow/CVAT) or use a ready-made YOLO fight dataset

**Project note:** Current backend fight endpoint expects a YOLO `.pt` (`FIGHT_MODEL_PATH`), but for quick training from this dataset, Option A is the most direct. Option B needs labeling work.

---

## 3) Recommended training target (best practical choice)

Generate a notebook for **Option A** (video classifier) using the good parts of `final-version.ipynb` with clean structure.

Recommended baseline:
- **MobileNetV2 + BiLSTM** (faster, lighter, good for FYP demo)
- Optional comparison: VGG16 + BiLSTM

---

## 4) Copy-paste prompt for another AI model

```text
You are an expert ML engineer. Generate a complete, runnable Jupyter notebook (.ipynb content or full Python cells) for training a violence detection model for a Final Year Project.

CONTEXT
- Existing notebooks used Real Life Violence Situations Dataset (Kaggle: mohamedmustafa/real-life-violence-situations-dataset).
- Dataset structure:
  Real Life Violence Dataset/
    Violence/
    NonViolence/
- Videos are labeled by folder name.
- I need a clean notebook that I can run on Kaggle (preferred) or Colab with minor path changes.

TASK
Create a video-violence classification training notebook (binary: Violence vs NonViolence) using frame-sequence modeling.

REQUIREMENTS
1) Config section (top of notebook)
- DATASET_DIR (default Kaggle path)
- WORK_DIR / CACHE_DIR
- IMG_SIZE = 128
- SEQ_LEN = 16
- BATCH_SIZE = 8
- EPOCHS = 30
- SEED = 42
- MODEL_NAME = "mobilenet_bilstm"
- TRAIN_SPLIT/VAL_SPLIT/TEST_SPLIT or train/test + val split

2) Imports and reproducibility
- os, cv2, random, numpy, pandas, matplotlib, seaborn, sklearn, tensorflow
- set random seeds (python, numpy, tensorflow)
- print TensorFlow version and GPU availability

3) Data loading
- recursively/robustly collect video file paths from Violence and NonViolence folders
- support common video extensions (.mp4, .avi, .mov, .mkv)
- create labels: Violence=1, NonViolence=0
- print class counts and total videos

4) Frame extraction + preprocessing
- function extract_frames(video_path, seq_len, img_size, cache_dir=None)
- uniformly sample SEQ_LEN frames over total frame count
- handle total_frames <= 0 (corrupted video): return None or skip
- for each sampled frame:
  - read frame; if fail -> black frame
  - resize to (IMG_SIZE, IMG_SIZE)
  - BGR to RGB
  - normalize to float32 /255.0
- ensure output shape is exactly (SEQ_LEN, IMG_SIZE, IMG_SIZE, 3)
- optional caching: save/load .npy per video filename in CACHE_DIR (validate shape before using cache)

5) Dataset build
- build lists/arrays X, y (or use generator for memory efficiency)
- skip broken videos safely with warning/count
- print final X shape, y shape, class distribution

6) Split
- stratified split into train/val/test (e.g. 70/15/15 or 80/10/10)
- print split sizes

7) tf.data pipeline
- create train/val/test datasets from generator or tensors
- batch, shuffle train only, prefetch(tf.data.AUTOTUNE)

8) Model
- Implement MobileNetV2 + BiLSTM baseline:
  - Input: (SEQ_LEN, IMG_SIZE, IMG_SIZE, 3)
  - TimeDistributed(MobileNetV2(include_top=False, weights='imagenet'))
  - TimeDistributed(GlobalAveragePooling2D())
  - Bidirectional(LSTM(64, return_sequences=False))
  - Dropout(0.5)
  - Dense(64, relu)
  - Dropout(0.3)
  - Dense(1, sigmoid, dtype='float32')
- Freeze most MobileNetV2 layers initially (option to unfreeze last few)
- model.summary()

9) Compile + train
- optimizer Adam(learning_rate=1e-4)
- loss binary_crossentropy
- metrics: accuracy, Precision, Recall, AUC
- callbacks: ModelCheckpoint(best .keras), EarlyStopping(monitor='val_loss', patience=5, restore_best_weights=True), ReduceLROnPlateau
- fit() with train and val datasets

10) Evaluation
- plot accuracy/loss curves
- evaluate on test set
- generate predictions on test set
- print classification report
- plot confusion matrix
- plot ROC curve and show AUC

11) Inference utilities
- predict_video(video_path): returns/pprints label + confidence
- show sampled frames and prediction for a random Violence and NonViolence video
- function should reuse same preprocessing (same SEQ_LEN/IMG_SIZE/normalization)

12) Save/export
- save final/best model to WORK_DIR (e.g. /kaggle/working/violence_mobilenet_bilstm.keras)
- save a small config.json with IMG_SIZE, SEQ_LEN, class_names, model_name

13) Notebook quality
- clear markdown headings per section
- robust error handling for bad videos
- no undefined variables / no cell-order bugs
- avoid loading duplicate/unused code
- keep code simple and commented where useful

OPTIONAL (bonus section, clearly separated)
- Add a comparison cell for VGG16+BiLSTM with same pipeline.
- Add a note that YOLO .pt fight-detection training requires a bbox-labeled YOLO dataset (different format) and is not directly trainable from class-folder videos alone.
```

---

## 5) Dataset preprocessing details (from notebooks, for reference)

### Common dataset pattern
```text
Real Life Violence Dataset/
  Violence/
    V_1.mp4 ...
  NonViolence/
    NV_1.mp4 ...
```

### Common preprocessing pattern
1. List videos in each class folder.
2. Read video with OpenCV.
3. Uniformly sample N frames.
4. Resize + RGB + normalize.
5. Build sequence tensor `(N, H, W, 3)`.
6. Label by folder/class.
7. Stratified split.
8. Train CNN+BiLSTM classifier.

### Recommended clean config
```python
IMG_SIZE = 128
SEQ_LEN = 16
BATCH_SIZE = 8
EPOCHS = 30
SEED = 42
CLASSES = ["NonViolence", "Violence"]  # or explicit map
```

---

## 6) Suggested notebook output names
- `violence_mobilenet_bilstm.keras` (best model)
- `violence_mobilenet_bilstm.h5` (optional compatibility export)
- `violence_config.json` (preprocessing config)

---

## 7) How this fits Campus Sentinel
- This trained classifier can be used as **Feature 5 (violence) clip-level model**.
- It is **not** a person detector (Feature 4 uses YOLOv8n person model).
- It is **not** a YOLO bbox `.pt` fight detector; integrating it into current `/api/detection/fight/` would require a small service change (TensorFlow sequence inference) instead of Ultralytics YOLO inference.

Recommended fast project path:
- Keep YOLOv8n for person detection (done).
- Use a YOLO fight `.pt` for current fight endpoint OR adapt backend to support `.keras` video-classifier models.
