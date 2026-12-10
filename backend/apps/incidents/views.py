from django.utils import timezone
from django.utils.dateparse import parse_datetime
from rest_framework import mixins, viewsets
from rest_framework.decorators import action
from rest_framework.exceptions import ValidationError
from rest_framework.parsers import FormParser, JSONParser, MultiPartParser
from rest_framework.response import Response

from apps.audit.utils import log_action
from apps.alerts.services import create_alerts_for_incident
from apps.cameras.views import IsStaffMember, Pagination

from .models import Incident
from .serializers import IncidentSerializer


class IncidentViewSet(
    mixins.CreateModelMixin,
    mixins.ListModelMixin,
    mixins.RetrieveModelMixin,
    viewsets.GenericViewSet,
):
    """No update or delete: incident history is preserved."""

    serializer_class = IncidentSerializer
    permission_classes = [IsStaffMember]
    pagination_class = Pagination
    parser_classes = [MultiPartParser, FormParser, JSONParser]

    def perform_create(self, serializer):
        incident = serializer.save()
        log_action(self.request, action="INCIDENT_CREATE", entity_type="Incident", entity_id=incident.id,
                   summary=f"Created incident {incident.type} on camera {incident.camera_id}")
        try:
            create_alerts_for_incident(incident)
        except Exception:
            # Incident is already stored; alert delivery failures are tracked in Alert records.
            pass

    def get_queryset(self):
        qs = Incident.objects.select_related("camera", "acknowledged_by", "resolved_by")
        params = self.request.query_params
        for name in ("type", "status", "severity"):
            value = (params.get(name) or "").strip().upper()
            if value:
                qs = qs.filter(**{name: value})
        camera = (params.get("camera") or "").strip()
        if camera:
            if not camera.isdecimal():
                raise ValidationError({"camera": "Must be a camera ID."})
            qs = qs.filter(camera_id=int(camera))
        search = (params.get("search") or "").strip()
        if search:
            qs = qs.filter(description__icontains=search)
        occurred_from = (params.get("occurred_from") or "").strip()
        if occurred_from:
            dt = parse_datetime(occurred_from)
            if not dt:
                raise ValidationError({"occurred_from": "Use ISO datetime format."})
            qs = qs.filter(occurred_at__gte=dt)
        occurred_to = (params.get("occurred_to") or "").strip()
        if occurred_to:
            dt = parse_datetime(occurred_to)
            if not dt:
                raise ValidationError({"occurred_to": "Use ISO datetime format."})
            qs = qs.filter(occurred_at__lte=dt)
        return qs

    @action(detail=True, methods=["post"])
    def acknowledge(self, request, pk=None):
        incident = self.get_object()
        if incident.status != Incident.Status.OPEN:
            raise ValidationError({"status": "Only open incidents can be acknowledged."})
        incident.status = Incident.Status.ACKNOWLEDGED
        incident.acknowledged_by = request.user
        incident.acknowledged_at = timezone.now()
        incident.save(update_fields=["status", "acknowledged_by", "acknowledged_at", "updated_at"])
        log_action(request, action="INCIDENT_ACKNOWLEDGE", entity_type="Incident", entity_id=incident.id,
                   summary=f"Acknowledged incident #{incident.id}")
        return Response(self.get_serializer(incident).data)

    @action(detail=True, methods=["post"])
    def resolve(self, request, pk=None):
        incident = self.get_object()
        closed = (Incident.Status.RESOLVED, Incident.Status.FALSE_POSITIVE)
        if incident.status in closed:
            raise ValidationError({"status": "Incident is already closed."})
        false_positive = str(request.data.get("false_positive", "")).lower() in ("true", "1")
        incident.status = closed[1] if false_positive else closed[0]
        incident.resolved_by = request.user
        incident.resolved_at = timezone.now()
        incident.resolution_note = str(request.data.get("note", ""))
        incident.save(update_fields=["status", "resolved_by", "resolved_at", "resolution_note", "updated_at"])
        log_action(request, action="INCIDENT_RESOLVE", entity_type="Incident", entity_id=incident.id,
                   summary=f"Resolved incident #{incident.id} as {incident.status}")
        return Response(self.get_serializer(incident).data)
