from django.contrib import admin

from .models import Camera


@admin.register(Camera)
class CameraAdmin(admin.ModelAdmin):
    list_display = ("code", "name", "location_name", "status", "is_active")
    list_filter = ("status", "is_active")
    search_fields = ("code", "name", "location_name")
