from django.contrib import admin

from .models import Incident


@admin.register(Incident)
class IncidentAdmin(admin.ModelAdmin):
    list_display = ("id", "type", "camera", "severity", "status", "occurred_at")
    list_filter = ("type", "severity", "status")
