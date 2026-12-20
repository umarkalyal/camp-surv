# 11 - App Workflow Redesign (Single-Camera Main Interface)

## Proposed Idea
Simplify the application around one primary camera and three clear security functions.

### Main Workflow
1. Admin/user configures **one primary camera** (RTSP/stream URL).
2. The **main interface** shows that camera as the central focus (live status/preview + quick actions).
3. The app offers **three main functionalities**:
   - **Intrusion Detection**
   - **Fight Detection**
   - **Logging** (incident/event logs and evidence)

This is a good idea for MVP/demo because it makes the product easier to understand and matches the real campus-security use case (one monitored feed, clear actions, clear outputs).

## Suggested UI Structure

### 1) Main Screen (Home)
- Show the **single configured camera** card/section at top:
  - camera name/location
  - status (active/offline)
  - stream URL/configured state
  - preview area (or "Open Live View" button; RTSP direct playback may still need gateway/worker)
- Show only **3 primary action cards/buttons**:
  1. **Intrusion Detection**
  2. **Fight Detection**
  3. **Logging**

### 2) Move Existing Test Cards
Move current testing/demo cards to a secondary page (e.g. **"Model Tests"** / **"Lab"** / **"Diagnostics"**):
- Person Detection Test
- Violence Predictor
- (optional) Fight Detection Test

Reason: these are useful for model validation, but they clutter the main operational workflow.

## What Changes Would Be Made (Simple)

### Frontend (Flutter)
- Update `HomePage` to:
  - load/display the primary camera (first active camera, or a configured default camera)
  - replace dashboard grid with 3 main function cards
  - add a small link/button to "Model Tests" page
- Add a **Model Tests** page/section and move existing cards/routes there:
  - `/detect/person`
  - `/detect/violence`
  - `/detect` (fight test)
- Keep existing modules accessible where needed (Cameras, Alerts, Incidents, Admin) via menu/settings, not as main clutter.

### Backend (Minimal)
- Keep current camera CRUD (still needed to set the one camera).
- Add a simple way to mark/select a **primary camera** (optional):
  - simplest now: use the first/only active camera
  - better later: add `is_primary` field on `Camera`
- Use existing incidents/logging for outputs:
  - Fight detection -> `VIOLENCE` incident
  - Intrusion detection -> `INTRUSION` incident (rule-based)
  - Logging -> incidents/alerts history pages

### Detection/Workflow Mapping
- **Fight Detection**: use existing violence model/inference pipeline; when violence detected, create incident + alert.
- **Intrusion Detection**: requires person detection + zone/rule logic (Feature 6). Simple MVP version can start with "person detected in restricted zone".
- **Logging**: use existing Incidents/Alerts pages as the unified log/audit view (filter by type/camera/time).

## Simple Implementation Plan
1. **UI first**: redesign Home to single-camera + 3 buttons; move test cards to a "Model Tests" page.
2. **Single-camera rule**: enforce/show one primary camera (UI constraint first; DB constraint optional later).
3. **Fight Detection button**: open/configure fight-detection flow for the primary camera (or start inference worker for that camera).
4. **Intrusion Detection button**: define restricted zone + run person detection rule; create intrusion incidents.
5. **Logging button**: open incidents/log view filtered for the primary camera.

## Notes / Risks
- RTSP live playback inside Flutter/web may still be limited; showing camera status + "Start Detection" + logs is a practical MVP.
- Intrusion detection is not just model inference; it needs zone/rule logic.
- For a clean demo, keep "model test" pages separate from the main operational interface.
