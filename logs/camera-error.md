    run_camera_inference(
    ~~~~~~~~~~~~~~~~~~~~^
        StreamInferenceOptions(
        ^^^^^^^^^^^^^^^^^^^^^^^
    ...<10 lines>...
        )
        ^
    )
    ^
  File "D:\fyp\camp-surv\backend\apps\detection\services\camera_stream.py", line 74, in run_camera_inference
    raise RuntimeError(f"Could not open stream: {options.source}")
RuntimeError: Could not open stream: rtsp://10.115.33.5:554/
(.venv) PS D:\fyp\camp-surv\backend> 