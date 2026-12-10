from django.conf import settings
from django.db import models


class Zone(models.Model):
    class ZoneType(models.TextChoices):
        RESTRICTED = "RESTRICTED", "Restricted"
        MONITORING = "MONITORING", "Monitoring"
        LOITERING = "LOITERING", "Loitering"
        CROWD = "CROWD", "Crowd"

    camera = models.ForeignKey("cameras.Camera", on_delete=models.CASCADE, related_name="zones")
    name = models.CharField(max_length=150)
    zone_type = models.CharField(max_length=30, choices=ZoneType.choices, default=ZoneType.MONITORING)
    # List of points: [{"x":0.1,"y":0.2}, ...] normalized 0..1 or pixel coords.
    geometry = models.JSONField(default=list)
    is_active = models.BooleanField(default=True)
    created_at = models.DateTimeField(auto_now_add=True)
    updated_at = models.DateTimeField(auto_now=True)

    class Meta:
        db_table = "cameras_zone"
        ordering = ["camera__code", "name"]
        indexes = [models.Index(fields=["camera", "is_active"]), models.Index(fields=["zone_type"])]

    def __str__(self):
        return f"{self.camera.code}:{self.name}"


class DetectionSetting(models.Model):
    class ScopeType(models.TextChoices):
        GLOBAL = "GLOBAL", "Global"
        CAMERA = "CAMERA", "Camera"

    scope_type = models.CharField(max_length=20, choices=ScopeType.choices, default=ScopeType.GLOBAL)
    camera = models.ForeignKey(
        "cameras.Camera", null=True, blank=True, on_delete=models.CASCADE, related_name="detection_settings"
    )
    person_confidence = models.FloatField(default=0.4)
    crowd_threshold = models.PositiveIntegerField(default=10)
    loiter_seconds = models.PositiveIntegerField(default=60)
    alert_cooldown_seconds = models.PositiveIntegerField(default=30)
    enabled_events = models.JSONField(default=list, blank=True)  # e.g. ["PERSON_DETECTED","CROWD"]
    is_active = models.BooleanField(default=True)
    updated_by = models.ForeignKey(
        settings.AUTH_USER_MODEL, null=True, blank=True, on_delete=models.SET_NULL, related_name="+"
    )
    created_at = models.DateTimeField(auto_now_add=True)
    updated_at = models.DateTimeField(auto_now=True)

    class Meta:
        db_table = "config_detection_setting"
        ordering = ["scope_type", "camera__code", "id"]

    def __str__(self):
        target = self.camera.code if self.camera_id else "GLOBAL"
        return f"{self.scope_type}:{target}"
