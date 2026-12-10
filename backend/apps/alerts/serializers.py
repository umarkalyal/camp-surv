from rest_framework import serializers

from .models import Alert


class AlertSerializer(serializers.ModelSerializer):
    incident_type = serializers.CharField(source="incident.type", read_only=True)
    incident_severity = serializers.CharField(source="incident.severity", read_only=True)
    camera_code = serializers.CharField(source="incident.camera.code", read_only=True)

    class Meta:
        model = Alert
        fields = [
            "id", "incident", "incident_type", "incident_severity", "camera_code",
            "channel", "target_role", "target_user", "title", "message", "status",
            "sent_at", "read_at", "created_at", "payload",
        ]
