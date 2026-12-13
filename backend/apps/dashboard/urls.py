from django.urls import path
from rest_framework.routers import DefaultRouter

from . import views

router = DefaultRouter()
router.register("users", views.AdminUserViewSet, basename="admin-user")
router.register("audit-logs", views.AuditLogViewSet, basename="audit-log")

urlpatterns = [
    path("stats/", views.StatsView.as_view(), name="admin-stats"),
    path("admins/", views.CreateAdminView.as_view(), name="create-admin"),
]
urlpatterns += router.urls
