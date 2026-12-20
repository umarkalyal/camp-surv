"""Top-level URL routes for admin, health check, and account APIs."""

from django.conf import settings
from django.conf.urls.static import static
from django.contrib import admin
from django.urls import include, path
from rest_framework.routers import SimpleRouter

from apps.cameras.views import CameraViewSet, camera_live_mjpg
from apps.core.views import health
from apps.detection.views import FightDetectionView, PersonDetectionView, ViolenceClassificationView
from apps.incidents.views import IncidentViewSet
from apps.audit.views import AuditLogViewSet
from apps.rules.views import DetectionSettingViewSet, ZoneViewSet
from apps.alerts.views import AlertViewSet

router = SimpleRouter()
router.register("cameras", CameraViewSet, basename="camera")
router.register("incidents", IncidentViewSet, basename="incident")
router.register("audit-logs", AuditLogViewSet, basename="audit-log")
router.register("zones", ZoneViewSet, basename="zone")
router.register("detection-settings", DetectionSettingViewSet, basename="detection-setting")
router.register("alerts", AlertViewSet, basename="alert")

urlpatterns = [
    path("admin/", admin.site.urls),
    path("api/health/", health),
    path("api/auth/", include("apps.accounts.urls")),
    path("api/cameras/<int:pk>/live.mjpg", camera_live_mjpg, name="camera-live-mjpg"),
    path("api/", include(router.urls)),
    path("api/detection/fight/", FightDetectionView.as_view(), name="fight-detection"),
    path("api/detection/person/", PersonDetectionView.as_view(), name="person-detection"),
    path("api/detection/violence/", ViolenceClassificationView.as_view(), name="violence-classification"),
] + static(settings.MEDIA_URL, document_root=settings.MEDIA_ROOT)
