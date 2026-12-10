from rest_framework import serializers

from apps.accounts.models import Role

from .models import Camera


class CameraSerializer(serializers.ModelSerializer):
    created_by_username = serializers.CharField(source="created_by.username", read_only=True)

    class Meta:
        model = Camera
        fields = [
            "id",
            "name",
            "code",
            "location_name",
            "description",
            "stream_url",
            "stream_type",
            "status",
            "is_active",
            "last_heartbeat_at",
            "created_by_username",
            "created_at",
            "updated_at",
        ]
        read_only_fields = ["id", "last_heartbeat_at", "created_by_username", "created_at", "updated_at"]

    def validate_code(self, value):
        code = (value or "").strip().upper()
        if not code:
            raise serializers.ValidationError("Code is required.")
        qs = Camera.objects.filter(code__iexact=code)
        if self.instance:
            qs = qs.exclude(pk=self.instance.pk)
        if qs.exists():
            raise serializers.ValidationError("Camera code already exists.")
        return code

    def validate_name(self, value):
        name = (value or "").strip()
        if not name:
            raise serializers.ValidationError("Name is required.")
        return name

    def validate_location_name(self, value):
        location = (value or "").strip()
        if not location:
            raise serializers.ValidationError("Location name is required.")
        return location

    def validate_stream_url(self, value):
        stream_url = (value or "").strip()
        if not stream_url:
            raise serializers.ValidationError("Stream URL is required.")
        allowed = ("rtsp://", "rtsps://", "http://", "https://", "file://", "rtmp://", "0")
        if not (stream_url.lower().startswith(allowed) or stream_url.isdigit()):
            raise serializers.ValidationError(
                "Stream URL must start with rtsp://, rtsps://, http://, https://, rtmp://, file://, or be a webcam index (e.g. 0)."
            )
        return stream_url

    def to_representation(self, instance):
        data = super().to_representation(instance)
        # Stream URLs can embed credentials, so only system admins see them.
        request = self.context.get("request")
        user = getattr(request, "user", None)
        is_admin = bool(user and user.is_authenticated and user.has_role(Role.Code.SYSTEM_ADMIN))
        if not is_admin:
            data.pop("stream_url", None)
        return data

