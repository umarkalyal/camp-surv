"""Authentication, profile, and role-management API views."""

from django.conf import settings
from django.contrib.auth import get_user_model
from django.contrib.auth.tokens import default_token_generator
from django.core.mail import send_mail
from django.utils.encoding import force_bytes
from django.utils.http import urlsafe_base64_encode
from rest_framework import generics, status
from rest_framework.exceptions import ValidationError
from rest_framework.permissions import AllowAny
from rest_framework.response import Response
from rest_framework.views import APIView
from rest_framework_simplejwt.exceptions import TokenError
from rest_framework_simplejwt.token_blacklist.models import BlacklistedToken, OutstandingToken
from rest_framework_simplejwt.tokens import RefreshToken
from rest_framework_simplejwt.views import TokenObtainPairView

from apps.audit.utils import log_action

from .models import Role
from .permissions import IsSystemAdminRole
from .serializers import (
    AssignRoleSerializer,
    ChangePasswordSerializer,
    LoginSerializer,
    PasswordResetConfirmSerializer,
    PasswordResetRequestSerializer,
    RegisterSerializer,
    RoleSerializer,
    UserSerializer,
)

User = get_user_model()


def revoke_all_tokens(user):
    """Blacklist all outstanding refresh tokens for a user."""
    for token in OutstandingToken.objects.filter(user=user):
        BlacklistedToken.objects.get_or_create(token=token)


class RegisterView(APIView):
    permission_classes = [AllowAny]
    authentication_classes = []
    throttle_scope = "auth"

    def post(self, request):
        serializer = RegisterSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        user = serializer.save()
        refresh = LoginSerializer.get_token(user)
        return Response(
            {
                "user": UserSerializer(user).data,
                "access": str(refresh.access_token),
                "refresh": str(refresh),
            },
            status=status.HTTP_201_CREATED,
        )


class LoginView(TokenObtainPairView):
    serializer_class = LoginSerializer
    throttle_scope = "auth"


class LogoutView(APIView):
    def post(self, request):
        raw = request.data.get("refresh")
        if not raw:
            raise ValidationError({"refresh": "Required."})
        try:
            RefreshToken(raw).blacklist()
        except TokenError:
            raise ValidationError({"refresh": "Invalid or expired token."})
        return Response(status=status.HTTP_204_NO_CONTENT)


class MeView(generics.RetrieveUpdateAPIView):
    serializer_class = UserSerializer
    http_method_names = ["get", "patch", "head", "options"]

    def get_object(self):
        return self.request.user


class ChangePasswordView(APIView):
    def post(self, request):
        serializer = ChangePasswordSerializer(data=request.data, context={"request": request})
        serializer.is_valid(raise_exception=True)
        request.user.set_password(serializer.validated_data["new_password"])
        request.user.save()
        revoke_all_tokens(request.user)
        return Response({"detail": "Password changed. Please log in again."})


class PasswordResetRequestView(APIView):
    permission_classes = [AllowAny]
    authentication_classes = []
    throttle_scope = "auth"

    def post(self, request):
        serializer = PasswordResetRequestSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)

        user = User.objects.filter(
            email__iexact=serializer.validated_data["email"], is_active=True
        ).first()
        if user:
            uid = urlsafe_base64_encode(force_bytes(user.pk))
            token = default_token_generator.make_token(user)
            send_mail(
                "Campus Surveillance password reset",
                f"uid: {uid}\ntoken: {token}\n\nValid for 1 hour.",
                settings.DEFAULT_FROM_EMAIL,
                [user.email],
            )

        return Response({"detail": "If the email exists, a reset code has been sent."})


class PasswordResetConfirmView(APIView):
    permission_classes = [AllowAny]
    authentication_classes = []
    throttle_scope = "auth"

    def post(self, request):
        serializer = PasswordResetConfirmSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        user = serializer.validated_data["user"]
        user.set_password(serializer.validated_data["new_password"])
        user.save()
        revoke_all_tokens(user)
        return Response({"detail": "Password reset successful."})


class RoleListView(generics.ListAPIView):
    serializer_class = RoleSerializer
    permission_classes = [IsSystemAdminRole]

    def get_queryset(self):
        # Ensure default roles exist for visibility/admin convenience.
        for code, label in Role.Code.choices:
            Role.objects.get_or_create(code=code, defaults={"name": label})
        return Role.objects.all().order_by("code")


class AssignRoleView(APIView):
    permission_classes = [IsSystemAdminRole]

    def post(self, request, user_id):
        try:
            target_user = User.objects.get(pk=user_id)
        except User.DoesNotExist:
            return Response(
                {"error": {"code": "not_found", "message": "User not found.", "details": None}},
                status=status.HTTP_404_NOT_FOUND,
            )

        serializer = AssignRoleSerializer(
            data=request.data, context={"request": request, "target_user": target_user}
        )
        serializer.is_valid(raise_exception=True)
        serializer.save()
        log_action(request, action="ROLE_ASSIGN", entity_type="User", entity_id=target_user.id,
                   summary=f"Assigned role {serializer.validated_data['role_code']} to {target_user.username}")
        return Response(UserSerializer(target_user).data, status=status.HTTP_200_OK)


class UserListView(generics.ListAPIView):
    serializer_class = UserSerializer
    permission_classes = [IsSystemAdminRole]

    def get_queryset(self):
        qs = User.objects.all().order_by("id")
        search = (self.request.query_params.get("search") or "").strip()
        if search:
            from django.db.models import Q
            qs = qs.filter(
                Q(username__icontains=search) |
                Q(email__icontains=search) |
                Q(first_name__icontains=search) |
                Q(last_name__icontains=search)
            )
        return qs


class UserDetailView(generics.RetrieveUpdateAPIView):
    serializer_class = UserSerializer
    permission_classes = [IsSystemAdminRole]
    queryset = User.objects.all()
    lookup_url_kwarg = "user_id"
    http_method_names = ["get", "patch", "head", "options"]

    def patch(self, request, *args, **kwargs):
        user = self.get_object()
        # Allow admin to activate/deactivate users.
        if "is_active" in request.data:
            user.is_active = bool(request.data.get("is_active"))
            user.save(update_fields=["is_active", "updated_at"])
            log_action(request, action="USER_UPDATE", entity_type="User", entity_id=user.id,
                       summary=f"Updated user {user.username} (is_active={user.is_active})")
        return Response(UserSerializer(user).data)

