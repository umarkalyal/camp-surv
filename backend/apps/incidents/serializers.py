from rest_framework import serializers

from .models import Incident


class IncidentSerializer(serializers.ModelSerializer):
    camera_code = serializers.CharField(source="camera.code", read_only=True)
    camera_name = serializers.CharField(source="camera.name", read_only=True)
    camera_location = serializers.CharField(source="camera.location_name", read_only=True)
    acknowledged_by_username = serializers.CharField(source="acknowledged_by.username", read_only=True)
    resolved_by_username = serializers.CharField(source="resolved_by.username", read_only=True)

    class Meta:
        model = Incident
        fields = [
            "id",
            "camera",
            "camera_code",
            "camera_name",
            "camera_location",
            "type",
            "severity",
            "status",
            "description",
            "occurred_at",
            "confidence",
            "snapshot",
            "clip",
            "metadata",
            "acknowledged_by",
            "acknowledged_by_username",
            "acknowledged_at",
            "resolved_by",
            "resolved_by_username",
            "resolved_at",
            "resolution_note",
            "created_at",
        ]
        # Status changes only through the acknowledge/resolve actions.
        read_only_fields = [
            "id",
            "status",
            "acknowledged_by",
            "acknowledged_by_username",
            "acknowledged_at",
            "resolved_by",
            "resolved_by_username",
            "resolved_at",
            "resolution_note",
            "created_at",
        ]

    def validate_confidence(self, value):
        if value is None:
            return value
        if value < 0 or value > 1:
            raise serializers.ValidationError("Confidence must be between 0 and 1.")
        return value
