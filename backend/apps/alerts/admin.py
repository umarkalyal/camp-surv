from django.contrib import admin

from .models import Alert


@admin.register(Alert)
class AlertAdmin(admin.ModelAdmin):
    list_display = ("id", "created_at", "channel", "status", "incident", "target_role", "target_user")
    list_filter = ("channel", "status")
