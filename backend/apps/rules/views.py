from rest_framework import viewsets

from apps.audit.utils import log_action
from apps.cameras.views import IsStaffMember, Pagination
from apps.accounts.permissions import IsSystemAdminRole

from .models import DetectionSetting, Zone
from .serializers import DetectionSettingSerializer, ZoneSerializer


class ZoneViewSet(viewsets.ModelViewSet):
    serializer_class = ZoneSerializer
    pagination_class = Pagination

    def get_permissions(self):
        if self.action in ("list", "retrieve"):
            return [IsStaffMember()]
        return [IsSystemAdminRole()]

    def get_queryset(self):
        qs = Zone.objects.select_related("camera")
        params = self.request.query_params
        camera = (params.get("camera") or "").strip()
        if camera.isdecimal():
            qs = qs.filter(camera_id=int(camera))
        zone_type = (params.get("zone_type") or "").strip().upper()
        if zone_type:
            qs = qs.filter(zone_type=zone_type)
        active = (params.get("is_active") or "").strip().lower()
        if active in {"true", "1"}:
            qs = qs.filter(is_active=True)
        elif active in {"false", "0"}:
            qs = qs.filter(is_active=False)
        return qs

    def perform_create(self, serializer):
        zone = serializer.save()
        log_action(self.request, action="ZONE_CREATE", entity_type="Zone", entity_id=zone.id,
                   summary=f"Created zone {zone.name}", new_values=ZoneSerializer(zone).data)

    def perform_update(self, serializer):
        zone = serializer.save()
        log_action(self.request, action="ZONE_UPDATE", entity_type="Zone", entity_id=zone.id,
                   summary=f"Updated zone {zone.name}", new_values=ZoneSerializer(zone).data)

    def perform_destroy(self, instance):
        log_action(self.request, action="ZONE_DELETE", entity_type="Zone", entity_id=instance.id,
                   summary=f"Deleted zone {instance.name}", old_values=ZoneSerializer(instance).data)
        instance.delete()


class DetectionSettingViewSet(viewsets.ModelViewSet):
    serializer_class = DetectionSettingSerializer
    pagination_class = Pagination

    def get_permissions(self):
        if self.action in ("list", "retrieve"):
            return [IsStaffMember()]
        return [IsSystemAdminRole()]

    def get_queryset(self):
        qs = DetectionSetting.objects.select_related("camera", "updated_by")
        params = self.request.query_params
        scope = (params.get("scope_type") or "").strip().upper()
        if scope:
            qs = qs.filter(scope_type=scope)
        camera = (params.get("camera") or "").strip()
        if camera.isdecimal():
            qs = qs.filter(camera_id=int(camera))
        return qs

    def perform_create(self, serializer):
        obj = serializer.save(updated_by=self.request.user)
        log_action(self.request, action="DETECTION_SETTING_CREATE", entity_type="DetectionSetting", entity_id=obj.id,
                   summary=f"Created detection setting ({obj.scope_type})", new_values=DetectionSettingSerializer(obj).data)

    def perform_update(self, serializer):
        obj = serializer.save(updated_by=self.request.user)
        log_action(self.request, action="DETECTION_SETTING_UPDATE", entity_type="DetectionSetting", entity_id=obj.id,
                   summary=f"Updated detection setting ({obj.scope_type})", new_values=DetectionSettingSerializer(obj).data)

    def perform_destroy(self, instance):
        log_action(self.request, action="DETECTION_SETTING_DELETE", entity_type="DetectionSetting", entity_id=instance.id,
                   summary="Deleted detection setting", old_values=DetectionSettingSerializer(instance).data)
        instance.delete()
