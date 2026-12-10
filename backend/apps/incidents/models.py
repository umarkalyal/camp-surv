from django.conf import settings
from django.core.validators import FileExtensionValidator, MaxValueValidator, MinValueValidator
from django.db import models
from django.utils import timezone


class Incident(models.Model):
    class Type(models.TextChoices):
        VIOLENCE = "VIOLENCE", "Violence"
        PERSON_DETECTED = "PERSON_DETECTED", "Person detected"
        CROWD = "CROWD", "Crowd"
        LOITERING = "LOITERING", "Loitering"
        INTRUSION = "INTRUSION", "Intrusion"

    class Severity(models.TextChoices):
        LOW = "LOW", "Low"
        MEDIUM = "MEDIUM", "Medium"
        HIGH = "HIGH", "High"
        CRITICAL = "CRITICAL", "Critical"

    class Status(models.TextChoices):
        OPEN = "OPEN", "Open"
        ACKNOWLEDGED = "ACKNOWLEDGED", "Acknowledged"
        RESOLVED = "RESOLVED", "Resolved"
        FALSE_POSITIVE = "FALSE_POSITIVE", "False positive"

    camera = models.ForeignKey("cameras.Camera", on_delete=models.PROTECT, related_name="incidents")
    type = models.CharField(max_length=40, choices=Type.choices)
    severity = models.CharField(max_length=20, choices=Severity.choices, default=Severity.MEDIUM)
    status = models.CharField(max_length=20, choices=Status.choices, default=Status.OPEN)
    description = models.TextField(blank=True)
    occurred_at = models.DateTimeField(default=timezone.now)
    confidence = models.FloatField(
        null=True, blank=True, validators=[MinValueValidator(0), MaxValueValidator(1)]
    )
    snapshot = models.FileField(
        upload_to="incidents/snapshots/%Y/%m/", blank=True,
        validators=[FileExtensionValidator(["jpg", "jpeg", "png"])],
    )
    clip = models.FileField(
        upload_to="incidents/clips/%Y/%m/", blank=True,
        validators=[FileExtensionValidator(["mp4", "avi", "mov", "mkv", "webm"])],
    )
    metadata = models.JSONField(default=dict, blank=True)
    acknowledged_by = models.ForeignKey(
        settings.AUTH_USER_MODEL, null=True, blank=True, on_delete=models.SET_NULL, related_name="+"
    )
    acknowledged_at = models.DateTimeField(null=True, blank=True)
    resolved_by = models.ForeignKey(
        settings.AUTH_USER_MODEL, null=True, blank=True, on_delete=models.SET_NULL, related_name="+"
    )
    resolved_at = models.DateTimeField(null=True, blank=True)
    resolution_note = models.TextField(blank=True)
    created_at = models.DateTimeField(auto_now_add=True)
    updated_at = models.DateTimeField(auto_now=True)

    class Meta:
        db_table = "incidents_incident"
        ordering = ["-occurred_at"]
        indexes = [
            models.Index(fields=["camera", "-occurred_at"]),
            models.Index(fields=["type", "status"]),
        ]

    def __str__(self):
        return f"#{self.pk} {self.type} ({self.status})"
