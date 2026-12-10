from django.utils import timezone
from rest_framework import mixins, viewsets
from rest_framework.decorators import action
from rest_framework.response import Response

from apps.cameras.views import IsStaffMember, Pagination

from .models import Alert
from .serializers import AlertSerializer


class AlertViewSet(mixins.ListModelMixin, mixins.RetrieveModelMixin, viewsets.GenericViewSet):
    serializer_class = AlertSerializer
    permission_classes = [IsStaffMember]
    pagination_class = Pagination

    def get_queryset(self):
        qs = Alert.objects.select_related("incident", "incident__camera")
        params = self.request.query_params
        channel = (params.get("channel") or "").strip().upper()
        if channel:
            qs = qs.filter(channel=channel)
        status_value = (params.get("status") or "").strip().upper()
        if status_value:
            qs = qs.filter(status=status_value)
        unread = (params.get("unread") or "").strip().lower()
        if unread in {"true", "1"}:
            qs = qs.exclude(status=Alert.Status.READ)
        return qs

    @action(detail=True, methods=["post"], url_path="mark-read")
    def mark_read(self, request, pk=None):
        alert = self.get_object()
        if alert.status != Alert.Status.READ:
            alert.status = Alert.Status.READ
            alert.read_at = timezone.now()
            alert.save(update_fields=["status", "read_at"])
        return Response(self.get_serializer(alert).data)

    @action(detail=False, methods=["post"], url_path="mark-all-read")
    def mark_all_read(self, request):
        qs = self.get_queryset().exclude(status=Alert.Status.READ)
        updated = qs.update(status=Alert.Status.READ, read_at=timezone.now())
        return Response({"updated": updated})
