# 09 - iCam365 Camera Integration with Arch Linux + YOLO

## 1. What Have We Done So Far?

### Step 1: Configured the Camera Using the Mobile App

First, we powered on the iCam365 camera and configured it through the iCam365 mobile application. This confirmed that the camera was powered on and functioning correctly through the app.

Our goal is to access the same camera's live video stream directly from the Arch Linux laptop.

### Step 2: Checked the Local IP Address of Arch Linux

We ran the following command:

```bash
ip -4 addr
```

The output showed that the laptop was connected to Wi-Fi through the `wlan0` interface, with the IP address `192.168.1.6/24`.

The `/24` subnet indicates that the laptop can generally communicate with devices within the `192.168.1.0/24` local network.

### Step 3: Discovered Devices Connected to the Network

We used the following command:

```bash
sudo nmap -sn 192.168.1.0/24
```

`nmap` is a network discovery and scanning tool. The `-sn` option performs host discovery without conducting a detailed port scan.

The scan identified a device at `192.168.1.17`, whose MAC vendor was displayed as `China Dragon Technology Limited`.

This was a strong candidate for our camera, although the vendor name alone was not sufficient to confirm its identity.

### Step 4: Scanned the Candidate Device's Ports

Next, we executed:

```bash
sudo nmap -sV -p 80,443,554,8000,8080,8554,8899,34567 192.168.1.17
```

The scan identified two open ports:

- Port `80`: HTTP
- Port `554`: RTSP

The device responded as an RTSP server on port 554. Additionally, the HTTP response displayed an ONVIF authentication challenge.

This indicates possible ONVIF support, although complete ONVIF compatibility has not yet been tested.

### Step 5: Tested the RTSP Stream Using FFprobe

We executed the following command:

```bash
ffprobe -rtsp_transport tcp -i rtsp://192.168.1.17:554/
```

FFprobe is a utility included with FFmpeg that analyzes media streams and retrieves their technical information.

It successfully opened the camera's RTSP stream and returned the following video specifications:

- Video codec: H.265 / HEVC
- Resolution: 1920 × 1080
- Frame rate: 12 FPS
- Audio: No audio stream detected

This confirmed that the camera's video stream was accessible through the RTSP URL.

## 2. Confirmed Results So Far

| Component | Confirmed Information |
|---|---|
| Laptop IP | `192.168.1.6` |
| Camera IP | `192.168.1.17` |
| RTSP URL | `rtsp://192.168.1.17:554/` |
| Video Codec | H.265 / HEVC |
| Resolution | 1920 × 1080 |
| Frame Rate | 12 FPS |
| RTSP Access | Successfully tested using FFprobe |
| ONVIF | Authentication challenge detected; complete testing pending |

**Important Note:** The camera's IP address `192.168.1.17` is assigned dynamically by the router through DHCP. It may change after a router restart or DHCP lease renewal.

To avoid future connection issues, assigning a DHCP reservation to the camera through the router settings would be useful.

## 3. What Are the Next Steps?

### Step 6: View the Live Video Stream in VLC

FFprobe has successfully retrieved the stream information. The next step is to verify actual video playback using VLC.

Run:

```bash
vlc rtsp://192.168.1.17:554/
```

If VLC displays the camera's live video, we will have successfully verified visual playback.

If VLC is not installed, install it using:

```bash
sudo pacman -S --needed vlc
```

### Step 7: Capture Frames Using Python and OpenCV

After verifying VLC playback, we will create a Python script to connect to the RTSP stream and continuously capture frames from the camera.

We will use OpenCV's `VideoCapture` functionality.

Initially, the objective will be limited to:

- Establishing a connection to the RTSP stream.
- Reading individual video frames.
- Displaying the captured frames.
- Verifying that frames are received consistently.

At this stage, we will not make any changes to the existing YOLO models or Django backend.

### Step 8: Test H.265 Compatibility with OpenCV

The camera uses the H.265 video codec. Therefore, we need to verify whether the installed OpenCV build and its FFmpeg backend can decode the stream correctly.

If OpenCV cannot read the stream directly, we can use FFmpeg as an alternative to decode the video and provide frames to Python.

We will avoid unnecessary transcoding because converting the video into another codec can significantly increase CPU usage.

The preferred approach is to decode the original stream without re-encoding it.

### Step 9: Feed Camera Frames into the Existing YOLO Models

Once Python can reliably capture frames, we will connect the camera stream to the existing YOLO models.

The objective will be to:

- Pass camera frames to the existing YOLO model.
- Verify person detection.
- Test the existing fight detection functionality.
- Display bounding boxes and confidence scores.
- Evaluate detection performance.

Since the camera provides 12 FPS, it does not necessarily mean YOLO must process all 12 frames every second.

We can introduce frame sampling based on the available hardware and model performance to maintain efficient processing.

### Step 10: Integrate YOLO with the Django Backend

After confirming that YOLO can reliably process the camera stream, we will integrate the detection output with the existing Django backend.

The integration will connect detections with the existing:

- Incidents
- Alerts
- Zones

We can record relevant information such as:

- Camera ID
- Detection timestamp
- Detection class
- Confidence score
- Detection status

Initially, we will perform local backend testing. Once the integration is stable, we can move towards frontend integration and live camera monitoring.

## 4. Overall System Architecture

```yaml
iCam365 Wi-Fi Camera
        |
        | RTSP (H.265, 1080p, 12 FPS)
        v
Python + OpenCV / FFmpeg
        |
        v
Existing YOLO Models
        |
        v
Django Backend
        |
        v
Incidents / Alerts / Zones
        |
        v
Frontend
```

## 5. Current Progress and Next Objective

We have successfully completed camera discovery, network identification, port scanning, and RTSP stream verification.

The camera is accessible through the RTSP protocol, and FFprobe has confirmed that it provides an H.265 video stream at 1920 × 1080 resolution and 12 FPS.

**Our immediate next objective is to verify live video playback in VLC.**

After that, we will move towards Python/OpenCV frame capture, followed by YOLO model integration and, finally, Django backend integration.

The existing YOLO models and Django backend are already available, so our primary focus is now on establishing a reliable connection between the camera and the existing detection system.
