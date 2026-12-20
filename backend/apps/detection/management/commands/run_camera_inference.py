from django.core.management.base import BaseCommand, CommandError

from apps.cameras.models import Camera
from apps.detection.services.camera_stream import StreamInferenceOptions, run_camera_inference


class Command(BaseCommand):
    help = "Run live RTSP inference (person detection + violence classification) for a camera or RTSP URL."

    def add_arguments(self, parser):
        parser.add_argument("--camera-id", type=int, help="Camera ID from the database (uses camera.stream_url)")
        parser.add_argument("--rtsp", type=str, help="RTSP/stream URL (overrides camera stream URL)")
        parser.add_argument("--display", action="store_true", default=True, help="Show live preview window (default)")
        parser.add_argument("--no-display", action="store_true", help="Run without preview window")
        parser.add_argument("--person-conf", type=float, default=0.40)
        parser.add_argument("--person-every", type=int, default=3)
        parser.add_argument("--violence-every", type=float, default=2.0)
        parser.add_argument("--violence-window", type=int, default=16)
        parser.add_argument("--violence-threshold", type=float, default=0.32)
        parser.add_argument("--cooldown", type=int, default=30, help="Incident cooldown seconds")
        parser.add_argument("--no-incidents", action="store_true", help="Do not create incidents/alerts")

    def handle(self, *args, **options):
        camera = None
        source = options.get("rtsp")

        camera_id = options.get("camera_id")
        if camera_id:
            try:
                camera = Camera.objects.get(pk=camera_id)
            except Camera.DoesNotExist as exc:
                raise CommandError(f"Camera not found: {camera_id}") from exc
            if not source:
                source = camera.stream_url

        if not source:
            raise CommandError("Provide --camera-id (with configured stream_url) or --rtsp.")

        run_camera_inference(
            StreamInferenceOptions(
                source=source,
                camera=camera,
                display=not options["no_display"],
                person_conf=options["person_conf"],
                person_every=options["person_every"],
                violence_every_seconds=options["violence_every"],
                violence_window=options["violence_window"],
                violence_threshold=options["violence_threshold"],
                create_incidents=not options["no_incidents"],
                incident_cooldown_seconds=options["cooldown"],
            )
        )
