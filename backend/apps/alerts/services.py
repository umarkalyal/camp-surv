from django.conf import settings
from django.core.mail import send_mail
from django.utils import timezone

from apps.accounts.models import Role, User

from .models import Alert


def create_alerts_for_incident(incident):
    """Create dashboard/email alerts for an incident (best effort)."""
    title = f"{incident.type} detected ({incident.severity})"
    message = (
        f"Incident #{incident.id} ({incident.type}, {incident.severity}) "
        f"on camera {incident.camera_id} at {incident.occurred_at:%Y-%m-%d %H:%M:%S %Z}. "
        f"{incident.description or ''}".strip()
    )
    payload = {
        "incident_id": incident.id,
        "camera_id": incident.camera_id,
        "type": incident.type,
        "severity": incident.severity,
        "status": incident.status,
    }

    # Dashboard alert (global for staff)
    Alert.objects.create(
        incident=incident,
        channel=Alert.Channel.DASHBOARD,
        target_role="STAFF",
        title=title,
        message=message,
        status=Alert.Status.SENT,
        sent_at=timezone.now(),
        payload=payload,
        dedupe_key=f"incident:{incident.id}:dashboard",
    )

    # Email alerts to active users with CSO/Security Guard/Admin roles.
    recipients = list(
        User.objects.filter(is_active=True, user_roles__role__code__in=[Role.Code.CSO, Role.Code.SECURITY_GUARD, Role.Code.SYSTEM_ADMIN])
        .exclude(email="")
        .distinct()
    )
    for user in recipients:
        alert = Alert.objects.create(
            incident=incident,
            channel=Alert.Channel.EMAIL,
            target_user=user,
            title=title,
            message=message,
            status=Alert.Status.PENDING,
            payload=payload,
            dedupe_key=f"incident:{incident.id}:email:{user.id}",
        )
        try:
            send_mail(title, message, settings.DEFAULT_FROM_EMAIL, [user.email], fail_silently=False)
            alert.status = Alert.Status.SENT
            alert.sent_at = timezone.now()
            alert.save(update_fields=["status", "sent_at"])
        except Exception as exc:
            alert.status = Alert.Status.FAILED
            alert.payload = {**payload, "error": str(exc)}
            alert.save(update_fields=["status", "payload"])

    # SMS placeholder (structure ready; integrate Twilio later)
    Alert.objects.create(
        incident=incident,
        channel=Alert.Channel.SMS,
        target_role="STAFF",
        title=title,
        message=message[:160],
        status=Alert.Status.FAILED,
        payload={**payload, "error": "SMS provider not configured (Twilio integration pending)."},
        dedupe_key=f"incident:{incident.id}:sms",
    )

    return True
