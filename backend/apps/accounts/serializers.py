"""Serializers for authentication, users, roles, and password flows."""

from django.contrib.auth import get_user_model, password_validation
from django.contrib.auth.tokens import default_token_generator
from django.core.exceptions import ValidationError as DjangoValidationError
from django.db import transaction
from django.utils.encoding import force_str
from django.utils.http import urlsafe_base64_decode
from rest_framework import serializers
from rest_framework_simplejwt.serializers import TokenObtainPairSerializer

from .models import Role, UserRole

User = get_user_model()


def check_password_strength(value, user=None):
    """Validate password using Django's configured password validators."""
    try:
        password_validation.validate_password(value, user=user)
    except DjangoValidationError as exc:
        raise serializers.ValidationError(list(exc.messages))
    return value


class RoleSerializer(serializers.ModelSerializer):
    class Meta:
        model = Role
        fields = ["id", "code", "name", "description"]
        read_only_fields = fields


class UserSerializer(serializers.ModelSerializer):
    roles = serializers.SerializerMethodField()
    role_codes = serializers.SerializerMethodField()

    class Meta:
        model = User
        fields = [
            "id",
            "username",
            "email",
            "first_name",
            "last_name",
            "phone_number",
            "is_active",
            "roles",
            "role_codes",
            "created_at",
            "updated_at",
        ]
        read_only_fields = [
            "id",
            "username",
            "email",
            "is_active",
            "roles",
            "role_codes",
            "created_at",
            "updated_at",
        ]

    def get_roles(self, obj):
        return RoleSerializer(
            [ur.role for ur in obj.user_roles.select_related("role").all()], many=True
        ).data

    def get_role_codes(self, obj):
        return [ur.role.code for ur in obj.user_roles.select_related("role").all()]


class RegisterSerializer(serializers.Serializer):
    username = serializers.CharField(max_length=150)
    email = serializers.EmailField()
    password = serializers.CharField(write_only=True, min_length=8)
    first_name = serializers.CharField(max_length=150, required=False, allow_blank=True)
    last_name = serializers.CharField(max_length=150, required=False, allow_blank=True)
    phone_number = serializers.CharField(max_length=32, required=False, allow_blank=True)

    def validate_username(self, value):
        value = value.strip()
        if User.objects.filter(username__iexact=value).exists():
            raise serializers.ValidationError("Username already taken.")
        return value

    def validate_email(self, value):
        value = value.lower()
        if User.objects.filter(email__iexact=value).exists():
            raise serializers.ValidationError("Email already registered.")
        return value

    def validate_password(self, value):
        return check_password_strength(value)

    @transaction.atomic
    def create(self, validated_data):
        password = validated_data.pop("password")
        user = User.objects.create_user(password=password, **validated_data)
        return user


class LoginSerializer(TokenObtainPairSerializer):
    @classmethod
    def get_token(cls, user):
        token = super().get_token(user)
        token["username"] = user.username
        token["roles"] = user.role_codes
        return token

    def validate(self, attrs):
        # Allow login with username as provided by SimpleJWT (USERNAME_FIELD=username).
        data = super().validate(attrs)
        data["user"] = UserSerializer(self.user).data
        return data


class ChangePasswordSerializer(serializers.Serializer):
    old_password = serializers.CharField(write_only=True)
    new_password = serializers.CharField(write_only=True)

    def validate_old_password(self, value):
        if not self.context["request"].user.check_password(value):
            raise serializers.ValidationError("Old password is incorrect.")
        return value

    def validate_new_password(self, value):
        return check_password_strength(value, self.context["request"].user)


class PasswordResetRequestSerializer(serializers.Serializer):
    email = serializers.EmailField()


class PasswordResetConfirmSerializer(serializers.Serializer):
    uid = serializers.CharField()
    token = serializers.CharField()
    new_password = serializers.CharField(write_only=True)

    def validate(self, attrs):
        try:
            user = User.objects.get(pk=force_str(urlsafe_base64_decode(attrs["uid"])))
        except (User.DoesNotExist, ValueError, TypeError, OverflowError):
            user = None

        if not user or not default_token_generator.check_token(user, attrs["token"]):
            raise serializers.ValidationError({"token": "Invalid or expired reset link."})

        check_password_strength(attrs["new_password"], user)
        attrs["user"] = user
        return attrs


class AssignRoleSerializer(serializers.Serializer):
    """Admin-only serializer for assigning a role to a user."""

    role_code = serializers.ChoiceField(choices=Role.Code.choices)

    def validate_role_code(self, value):
        role, _ = Role.objects.get_or_create(
            code=value,
            defaults={"name": Role.Code(value).label, "description": ""},
        )
        self.context["role"] = role
        return value

    def save(self, **kwargs):
        user = self.context["target_user"]
        role = self.context["role"]
        assigned_by = self.context["request"].user
        user_role, _ = UserRole.objects.get_or_create(
            user=user, role=role, defaults={"assigned_by": assigned_by}
        )
        return user_role
