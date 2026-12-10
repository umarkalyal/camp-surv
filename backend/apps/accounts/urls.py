"""URL routes for authentication and account management."""

from django.urls import path
from rest_framework_simplejwt.views import TokenRefreshView

from . import views

urlpatterns = [
    path("register/", views.RegisterView.as_view(), name="auth-register"),
    path("login/", views.LoginView.as_view(), name="auth-login"),
    path("refresh/", TokenRefreshView.as_view(), name="auth-refresh"),
    path("logout/", views.LogoutView.as_view(), name="auth-logout"),
    path("me/", views.MeView.as_view(), name="auth-me"),
    path("password/change/", views.ChangePasswordView.as_view(), name="auth-password-change"),
    path("password/reset/", views.PasswordResetRequestView.as_view(), name="auth-password-reset"),
    path(
        "password/reset/confirm/",
        views.PasswordResetConfirmView.as_view(),
        name="auth-password-reset-confirm",
    ),
    path("roles/", views.RoleListView.as_view(), name="auth-roles"),
    path("users/", views.UserListView.as_view(), name="auth-users"),
    path("users/<int:user_id>/", views.UserDetailView.as_view(), name="auth-user-detail"),
    path("users/<int:user_id>/roles/", views.AssignRoleView.as_view(), name="auth-assign-role"),
]
