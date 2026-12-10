from django.conf import settings
from django.db import models


class Alert(models.Model):
    class Channel(models.TextChoices):
        DASHBOARD = "DASHBOARD", "Dashboard"
        EMAIL = "EMAIL", "Email"
        SMS = "SMS", "SMS"

    class Status(models.TextChoices):
        PENDING = "PENDING", "Pending"
        SENT = "SENT", "Sent"
        FAILED = "FAILED", "Failed"
        READ = "READ", "Read"

    incident = models.ForeignKey("incidents.Incident", on_delete=models.CASCADE, related_name="alerts")
    channel = models.CharField(max_length=20, choices=Channel.choices, default=Channel.DASHBOARD)
    target_role = models.CharField(max_length=50, blank=True)
    target_user = models.ForeignKey(
        settings.AUTH_USER_MODEL, null=True, blank=True, on_delete=models.SET_NULL, related_name="alerts"
    )
    title = models.CharField(max_length=255)
    message = models.TextField(blank=True)
    status = models.CharField(max_length=20, choices=Status.choices, default=Status.PENDING)
    dedupe_key = models.CharField(max_length=255, blank=True)
    payload = models.JSONField(default=dict, blank=True)
    sent_at = models.DateTimeField(null=True, blank=True)
    read_at = models.DateTimeField(null=True, blank=True)
    created_at = models.DateTimeField(auto_now_add=True)

    class Meta:
        db_table = "alerts_alert"
        ordering = ["-created_at"]
        indexes = [models.Index(fields=["-created_at"]), models.Index(fields=["status", "channel"])]

    def __str__(self):
        return f"Alert#{self.pk} {self.channel} {self.status}"
