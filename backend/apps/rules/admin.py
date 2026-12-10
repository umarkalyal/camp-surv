from django.contrib import admin

from .models import DetectionSetting, Zone


@admin.register(Zone)
class ZoneAdmin(admin.ModelAdmin):
    list_display = ("id", "name", "camera", "zone_type", "is_active")
    list_filter = ("zone_type", "is_active")
    search_fields = ("name", "camera__code", "camera__name")


@admin.register(DetectionSetting)
class DetectionSettingAdmin(admin.ModelAdmin):
    list_display = ("id", "scope_type", "camera", "person_confidence", "crowd_threshold", "loiter_seconds", "is_active")
    list_filter = ("scope_type", "is_active")
