from django.contrib.auth import get_user_model
from django.db.models import Count
from rest_framework import generics, mixins, status, viewsets
from rest_framework.decorators import action
from rest_framework.response import Response
from rest_framework.views import APIView

from apps.medications.models import Distribution, MedicationDonation, MedicationRequest
from apps.notifications.models import Notification
from apps.notifications.services import notify
from apps.resources.models import ResourceDonation, ResourceRequest
from common.exceptions import DomainError
from common.permissions import IsAdminRole, IsSuperAdmin

from .models import AuditLog
from .serializers import AdminUserSerializer, AuditLogSerializer, CreateAdminSerializer, VerifySerializer
from .services import log_action

User = get_user_model()


def _counts_by_status(queryset):
    return dict(queryset.values_list("status").annotate(n=Count("id")))


class StatsView(APIView):
    permission_classes = [IsAdminRole]

    def get(self, request):
        return Response(
            {
                "users": dict(User.objects.values_list("role").annotate(n=Count("id"))),
                "pending_verifications": User.objects.filter(
                    role__in=[User.Role.PHARMACY, User.Role.ORGANIZATION], is_verified=False, is_active=True
                ).count(),
                "resource_donations": _counts_by_status(ResourceDonation.objects),
                "resource_requests": _counts_by_status(ResourceRequest.objects),
                "medication_donations": _counts_by_status(MedicationDonation.objects),
                "medication_requests": _counts_by_status(MedicationRequest.objects),
                "distributions": Distribution.objects.count(),
            }
        )


class AdminUserViewSet(mixins.ListModelMixin, mixins.RetrieveModelMixin, viewsets.GenericViewSet):
    serializer_class = AdminUserSerializer
    permission_classes = [IsAdminRole]
    filterset_fields = ["role", "is_verified", "is_active"]
    search_fields = [
        "email",
        "first_name",
        "last_name",
        "pharmacy_profile__pharmacy_name",
        "organization_profile__name",
    ]
    queryset = User.objects.select_related("pharmacy_profile", "organization_profile").order_by(
        "-date_joined"
    )

    def _guard(self, target):
        if target == self.request.user:
            raise DomainError("لا يمكنك تنفيذ هذه العملية على حسابك.")
        if target.is_superuser and not self.request.user.is_superuser:
            raise DomainError("لا يمكن تعديل حساب المدير العام.")

    @action(detail=True, methods=["post"])
    def verify(self, request, pk=None):
        user = self.get_object()
        self._guard(user)
        data = VerifySerializer(data=request.data)
        data.is_valid(raise_exception=True)
        approve, note = data.validated_data["approve"], data.validated_data.get("note", "")
        user.is_verified = approve
        user.verification_note = note
        user.save(update_fields=["is_verified", "verification_note"])
        log_action(request.user, "verify_user" if approve else "reject_user", user, note=note)
        notify(
            user,
            Notification.Kind.VERIFICATION,
            "تم توثيق حسابك" if approve else "لم يتم توثيق حسابك",
            "يمكنك الآن استخدام كل ميزات مشاركة." if approve else (note or "تواصل مع الإدارة."),
        )
        return Response(self.get_serializer(user).data)

    @action(detail=True, methods=["post"])
    def suspend(self, request, pk=None):
        return self._set_active(False)

    @action(detail=True, methods=["post"])
    def activate(self, request, pk=None):
        return self._set_active(True)

    def _set_active(self, active):
        user = self.get_object()
        self._guard(user)
        user.is_active = active
        user.save(update_fields=["is_active"])
        log_action(self.request.user, "activate_user" if active else "suspend_user", user)
        return Response(self.get_serializer(user).data)


class CreateAdminView(generics.GenericAPIView):
    permission_classes = [IsSuperAdmin]
    serializer_class = CreateAdminSerializer

    def post(self, request):
        serializer = self.get_serializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        admin = User.objects.create_user(
            role=User.Role.ADMIN, is_staff=True, is_verified=True, **serializer.validated_data
        )
        log_action(request.user, "create_admin", admin)
        return Response(AdminUserSerializer(admin).data, status=status.HTTP_201_CREATED)


class AuditLogViewSet(mixins.ListModelMixin, viewsets.GenericViewSet):
    serializer_class = AuditLogSerializer
    permission_classes = [IsAdminRole]
    queryset = AuditLog.objects.select_related("actor")
    filterset_fields = ["action", "target_type", "actor"]
