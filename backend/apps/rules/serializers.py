from rest_framework import serializers

from .models import DetectionSetting, Zone


class ZoneSerializer(serializers.ModelSerializer):
    camera_code = serializers.CharField(source="camera.code", read_only=True)
    camera_name = serializers.CharField(source="camera.name", read_only=True)

    class Meta:
        model = Zone
        fields = [
            "id",
            "camera",
            "camera_code",
            "camera_name",
            "name",
            "zone_type",
            "geometry",
            "is_active",
            "created_at",
            "updated_at",
        ]
        read_only_fields = ["id", "created_at", "updated_at"]

    def validate_name(self, value):
        name = (value or "").strip()
        if not name:
            raise serializers.ValidationError("Name is required.")
        return name

    def validate_geometry(self, value):
        if not isinstance(value, list) or len(value) < 3:
            raise serializers.ValidationError("Geometry must be a list of at least 3 points.")
        normalized = []
        for point in value:
            if not isinstance(point, dict) or "x" not in point or "y" not in point:
                raise serializers.ValidationError("Each point must be an object with x and y.")
            try:
                x = float(point["x"])
                y = float(point["y"])
            except (TypeError, ValueError):
                raise serializers.ValidationError("Point coordinates must be numbers.")
            normalized.append({"x": x, "y": y})
        return normalized


class DetectionSettingSerializer(serializers.ModelSerializer):
    camera_code = serializers.CharField(source="camera.code", read_only=True)
    updated_by_username = serializers.CharField(source="updated_by.username", read_only=True)

    class Meta:
        model = DetectionSetting
        fields = [
            "id",
            "scope_type",
            "camera",
            "camera_code",
            "person_confidence",
            "crowd_threshold",
            "loiter_seconds",
            "alert_cooldown_seconds",
            "enabled_events",
            "is_active",
            "updated_by_username",
            "created_at",
            "updated_at",
        ]
        read_only_fields = ["id", "updated_by_username", "created_at", "updated_at"]

    def validate(self, attrs):
        scope = attrs.get("scope_type", getattr(self.instance, "scope_type", None))
        camera = attrs.get("camera", getattr(self.instance, "camera", None))
        if scope == DetectionSetting.ScopeType.GLOBAL and camera is not None:
            raise serializers.ValidationError({"camera": "Global settings cannot be tied to a camera."})
        if scope == DetectionSetting.ScopeType.CAMERA and camera is None:
            raise serializers.ValidationError({"camera": "Camera is required for CAMERA scope."})

        for field in ("person_confidence",):
            if field in attrs and attrs[field] is not None:
                val = float(attrs[field])
                if val < 0 or val > 1:
                    raise serializers.ValidationError({field: "Must be between 0 and 1."})
        for field in ("crowd_threshold", "loiter_seconds", "alert_cooldown_seconds"):
            if field in attrs and attrs[field] is not None and int(attrs[field]) < 0:
                raise serializers.ValidationError({field: "Must be >= 0."})
        return attrs
