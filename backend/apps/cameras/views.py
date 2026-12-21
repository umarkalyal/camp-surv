from django.db.models import Count, ProtectedError, Q
from rest_framework import status, viewsets
from rest_framework.decorators import action
from rest_framework.pagination import PageNumberPagination
from rest_framework.response import Response

from apps.accounts.permissions import HasRole, IsSystemAdminRole
from apps.audit.utils import log_action

from .models import Camera
from .serializers import CameraSerializer

import time

from django.http import StreamingHttpResponse
from django.shortcuts import get_object_or_404


class IsStaffMember(HasRole):
    """Any of the three SRS roles (read access for camera management)."""

    roles = ("CSO", "SECURITY_GUARD", "SYSTEM_ADMIN")


class CameraPagination(PageNumberPagination):
    page_size = 50
    page_size_query_param = "page_size"
    max_page_size = 200


# Backward-compatible alias (used by other apps).
Pagination = CameraPagination


class CameraViewSet(viewsets.ModelViewSet):
    serializer_class = CameraSerializer
    pagination_class = CameraPagination
    ordering = ["code"]

    def get_permissions(self):
        if self.action in ("list", "retrieve", "summary"):
            return [IsStaffMember()]
        return [IsSystemAdminRole()]

    def get_queryset(self):
        qs = Camera.objects.select_related("created_by").all().order_by("code")

        params = self.request.query_params
        status_value = (params.get("status") or "").strip().upper()
        if status_value:
            qs = qs.filter(status=status_value)

        stream_type = (params.get("stream_type") or "").strip().upper()
        if stream_type:
            qs = qs.filter(stream_type=stream_type)

        is_active = (params.get("is_active") or "").strip().lower()
        if is_active in {"true", "1", "yes"}:
            qs = qs.filter(is_active=True)
        elif is_active in {"false", "0", "no"}:
            qs = qs.filter(is_active=False)

        location = (params.get("location") or "").strip()
        if location:
            qs = qs.filter(location_name__icontains=location)

        search = (params.get("search") or "").strip()
        if search:
            qs = qs.filter(
                Q(name__icontains=search)
                | Q(code__icontains=search)
                | Q(location_name__icontains=search)
                | Q(description__icontains=search)
            )

        return qs

    def perform_create(self, serializer):
        camera = serializer.save(created_by=self.request.user)
        log_action(self.request, action="CAMERA_CREATE", entity_type="Camera", entity_id=camera.id,
                   summary=f"Created camera {camera.code}", new_values=CameraSerializer(camera, context={"request": self.request}).data)

    def perform_update(self, serializer):
        camera = serializer.save()
        log_action(self.request, action="CAMERA_UPDATE", entity_type="Camera", entity_id=camera.id,
                   summary=f"Updated camera {camera.code}", new_values=CameraSerializer(camera, context={"request": self.request}).data)

    def destroy(self, request, *args, **kwargs):
        camera = self.get_object()
        try:
            response = super().destroy(request, *args, **kwargs)
            log_action(request, action="CAMERA_DELETE", entity_type="Camera", entity_id=camera.id,
                       summary=f"Deleted camera {camera.code}")
            return response
        except ProtectedError:
            # Preserve history: cameras linked to incidents should be deactivated, not deleted.
            camera.is_active = False
            camera.status = Camera.Status.INACTIVE
            camera.save(update_fields=["is_active", "status", "updated_at"])
            log_action(request, action="CAMERA_DEACTIVATE", entity_type="Camera", entity_id=camera.id,
                       summary=f"Deactivated camera {camera.code} (has linked incidents)")
            return Response(
                {
                    "error": {
                        "code": "camera_in_use",
                        "message": "Camera has linked incidents and was deactivated instead of deleted.",
                        "details": {"camera_id": camera.id, "is_active": camera.is_active},
                    }
                },
                status=status.HTTP_409_CONFLICT,
            )

    @action(detail=True, methods=["post"], url_path="set-status")
    def set_status(self, request, pk=None):
        camera = self.get_object()
        new_status = (request.data.get("status") or "").strip().upper()
        valid = {choice for choice, _ in Camera.Status.choices}
        if new_status not in valid:
            return Response(
                {
                    "error": {
                        "code": "invalid_status",
                        "message": f"Status must be one of: {', '.join(sorted(valid))}.",
                        "details": None,
                    }
                },
                status=status.HTTP_400_BAD_REQUEST,
            )
        camera.status = new_status
        if new_status == Camera.Status.ACTIVE:
            camera.is_active = True
            camera.save(update_fields=["status", "is_active", "updated_at"])
        else:
            camera.save(update_fields=["status", "updated_at"])
        log_action(request, action="CAMERA_STATUS_CHANGE", entity_type="Camera", entity_id=camera.id,
                   summary=f"Set camera {camera.code} status to {new_status}")
        return Response(self.get_serializer(camera).data)

    @action(detail=False, methods=["get"], url_path="summary")
    def summary(self, request):
        qs = Camera.objects.all()
        by_status = {row["status"]: row["count"] for row in qs.values("status").annotate(count=Count("id"))}
        return Response(
            {
                "total": qs.count(),
                "active": qs.filter(is_active=True).count(),
                "inactive": qs.filter(is_active=False).count(),
                "by_status": {
                    "ACTIVE": by_status.get("ACTIVE", 0),
                    "INACTIVE": by_status.get("INACTIVE", 0),
                    "OFFLINE": by_status.get("OFFLINE", 0),
                    "ERROR": by_status.get("ERROR", 0),
                },
            }
        )


def camera_live_mjpg(request, pk):
    """MJPEG live stream for a camera.

    Prefers worker-published frames (includes detection overlays). If no worker
    frame is available, falls back to reading the camera stream directly.
    Switches back to worker frames automatically when they appear.
    """
    camera = get_object_or_404(Camera, pk=pk)
    source = (camera.stream_url or "").strip()
    if not source:
        return Response(
            {"error": {"code": "missing_stream_url", "message": "Camera has no stream URL configured.", "details": None}},
            status=status.HTTP_400_BAD_REQUEST,
        )

    def generate():
        from apps.detection.services.frame_store import read_frame
        import cv2

        cap = None
        last = None
        last_open_attempt = 0.0

        try:
            while True:
                jpg = read_frame(camera.id)
                if jpg:
                    # Worker frame available (includes overlays). Release fallback capture.
                    if cap is not None:
                        try:
                            cap.release()
                        except Exception:
                            pass
                        cap = None
                    if jpg != last:
                        last = jpg
                        yield (
                            b"--frame\r\n"
                            b"Content-Type: image/jpeg\r\n"
                            b"Content-Length: " + str(len(jpg)).encode() + b"\r\n\r\n" + jpg + b"\r\n"
                        )
                    time.sleep(0.05)
                    continue

                # No worker frame: fallback to direct camera stream.
                now = time.time()
                if cap is None or not cap.isOpened():
                    if now - last_open_attempt < 1.0:
                        time.sleep(0.2)
                        continue
                    if cap is not None:
                        try:
                            cap.release()
                        except Exception:
                            pass
                    cap = cv2.VideoCapture(source, cv2.CAP_FFMPEG)
                    cap.set(cv2.CAP_PROP_BUFFERSIZE, 1)
                    last_open_attempt = now
                    if not cap.isOpened():
                        time.sleep(0.5)
                        continue

                ok, frame = cap.read()
                if not ok:
                    try:
                        cap.release()
                    except Exception:
                        pass
                    cap = None
                    time.sleep(0.3)
                    continue

                h, w = frame.shape[:2]
                max_w = 960
                if w > max_w:
                    scale = max_w / float(w)
                    frame = cv2.resize(frame, (int(w * scale), int(h * scale)), interpolation=cv2.INTER_AREA)

                ok, buf = cv2.imencode(".jpg", frame, [int(cv2.IMWRITE_JPEG_QUALITY), 70])
                if not ok:
                    continue
                jpg = buf.tobytes()
                yield (
                    b"--frame\r\n"
                    b"Content-Type: image/jpeg\r\n"
                    b"Content-Length: " + str(len(jpg)).encode() + b"\r\n\r\n" + jpg + b"\r\n"
                )
                time.sleep(0.03)
        finally:
            if cap is not None:
                try:
                    cap.release()
                except Exception:
                    pass

    return StreamingHttpResponse(generate(), content_type="multipart/x-mixed-replace; boundary=frame")
