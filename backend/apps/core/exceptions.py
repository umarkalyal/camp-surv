"""Consistent API error response formatting for DRF exceptions."""

from rest_framework.views import exception_handler


def api_exception_handler(exc, context):
    """Return DRF errors in a standard envelope."""
    response = exception_handler(exc, context)
    if response is None:
        return None

    data = response.data
    code = getattr(exc, "default_code", "error")

    if isinstance(data, dict) and "detail" in data:
        message = str(data["detail"])
        extra = {k: v for k, v in data.items() if k != "detail"}
        details = extra or None
    else:
        message = "Validation failed." if response.status_code == 400 else "Request failed."
        details = data

    response.data = {"error": {"code": code, "message": message, "details": details}}
    return response
