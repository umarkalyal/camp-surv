"""Role-based permission classes for the surveillance platform."""

from rest_framework.permissions import BasePermission

from .models import Role


class HasRole(BasePermission):
    """Allow access when the authenticated user has one of the allowed roles."""

    roles: tuple[str, ...] = ()

    def has_permission(self, request, view):
        user = request.user
        if not (user and user.is_authenticated):
            return False
        if user.is_superuser:
            return True
        return user.user_roles.filter(role__code__in=self.roles).exists()


class IsCSORole(HasRole):
    roles = (Role.Code.CSO,)


class IsSecurityGuardRole(HasRole):
    roles = (Role.Code.SECURITY_GUARD,)


class IsSystemAdminRole(HasRole):
    roles = (Role.Code.SYSTEM_ADMIN,)


class IsCSOOrSystemAdmin(HasRole):
    roles = (Role.Code.CSO, Role.Code.SYSTEM_ADMIN)
