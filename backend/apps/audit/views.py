from rest_framework import viewsets

from apps.accounts.permissions import IsSystemAdminRole
from apps.cameras.views import Pagination

from .models import AuditLog
from .serializers import AuditLogSerializer


class AuditLogViewSet(viewsets.ReadOnlyModelViewSet):
    serializer_class = AuditLogSerializer
    permission_classes = [IsSystemAdminRole]
    pagination_class = Pagination

    def get_queryset(self):
        qs = AuditLog.objects.select_related("actor")
        params = self.request.query_params
        for name in ("action", "entity_type", "entity_id"):
            value = (params.get(name) or "").strip()
            if value:
                qs = qs.filter(**{name: value})
        actor = (params.get("actor") or "").strip()
        if actor.isdecimal():
            qs = qs.filter(actor_id=int(actor))
        search = (params.get("search") or "").strip()
        if search:
            qs = qs.filter(summary__icontains=search)
        return qs
