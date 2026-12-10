from django.conf import settings
from django.db import models


class Camera(models.Model):
    class StreamType(models.TextChoices):
        RTSP = "RTSP", "RTSP"
        HTTP = "HTTP", "HTTP"
        FILE = "FILE", "File"
        WEBCAM = "WEBCAM", "Webcam"

    class Status(models.TextChoices):
        ACTIVE = "ACTIVE", "Active"
        INACTIVE = "INACTIVE", "Inactive"
        OFFLINE = "OFFLINE", "Offline"
        ERROR = "ERROR", "Error"

    name = models.CharField(max_length=150)
    code = models.CharField(max_length=64, unique=True)
    location_name = models.CharField(max_length=255)
    description = models.TextField(blank=True)
    stream_url = models.CharField(max_length=500)
    stream_type = models.CharField(max_length=30, choices=StreamType.choices, default=StreamType.RTSP)
    status = models.CharField(max_length=30, choices=Status.choices, default=Status.INACTIVE)
    is_active = models.BooleanField(default=True)
    last_heartbeat_at = models.DateTimeField(null=True, blank=True)
    created_by = models.ForeignKey(
        settings.AUTH_USER_MODEL, null=True, blank=True, on_delete=models.SET_NULL, related_name="+"
    )
    created_at = models.DateTimeField(auto_now_add=True)
    updated_at = models.DateTimeField(auto_now=True)

    class Meta:
        db_table = "cameras_camera"
        ordering = ["code"]

    def __str__(self):
        return f"{self.code} - {self.name}"
