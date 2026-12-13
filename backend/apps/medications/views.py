from datetime import timedelta

from django.db.models import Count, Q, Sum
from django.utils import timezone
from rest_framework import mixins, permissions, viewsets
from rest_framework.decorators import action
from rest_framework.parsers import FormParser, JSONParser, MultiPartParser
from rest_framework.response import Response
from rest_framework.views import APIView

from common.permissions import IsDonorOrBeneficiary, IsVerifiedPharmacy

from . import services
from .models import Distribution, MedicationDonation, MedicationRequest
from .serializers import (
    DistributionSerializer,
    MedicationDonationSerializer,
    MedicationRequestSerializer,
    ReviewSerializer,
)


def _scope(queryset, user, owner_field):
    """Owners see their own rows, pharmacies the rows sent to them, admins everything."""
    if user.is_platform_admin:
        return queryset
    if user.role == "pharmacy":
        return queryset.filter(pharmacy=user)
    return queryset.filter(**{owner_field: user})


class MedicationDonationViewSet(
    mixins.CreateModelMixin, mixins.ListModelMixin, mixins.RetrieveModelMixin, viewsets.GenericViewSet
):
    serializer_class = MedicationDonationSerializer
    filterset_fields = ["status", "form"]
    search_fields = ["medication_name"]
    ordering_fields = ["created_at", "expiry_date"]
    parser_classes = [JSONParser, MultiPartParser, FormParser]

    def get_permissions(self):
        if self.action == "create":
            return [IsDonorOrBeneficiary()]
        if self.action == "review":
            return [IsVerifiedPharmacy()]
        return [permissions.IsAuthenticated()]

    def get_queryset(self):
        queryset = MedicationDonation.objects.select_related(
            "donor__organization_profile", "pharmacy__pharmacy_profile"
        )
        return _scope(queryset, self.request.user, "donor")

    def perform_create(self, serializer):
        serializer.instance = services.create_donation(self.request.user, **serializer.validated_data)

    @action(detail=True, methods=["post"])
    def review(self, request, pk=None):
        data = ReviewSerializer(data=request.data)
        data.is_valid(raise_exception=True)
        donation = services.review_donation(
            request.user,
            self.get_object(),
            data.validated_data["approve"],
            data.validated_data.get("note", ""),
        )
        return Response(self.get_serializer(donation).data)

    @action(detail=True, methods=["post"])
    def cancel(self, request, pk=None):
        donation = services.cancel_donation(request.user, self.get_object())
        return Response(self.get_serializer(donation).data)


class MedicationRequestViewSet(
    mixins.CreateModelMixin, mixins.ListModelMixin, mixins.RetrieveModelMixin, viewsets.GenericViewSet
):
    serializer_class = MedicationRequestSerializer
    filterset_fields = ["status", "urgency"]
    search_fields = ["medication_name"]
    ordering_fields = ["created_at", "urgency"]
    parser_classes = [JSONParser, MultiPartParser, FormParser]

    def get_permissions(self):
        if self.action == "create":
            return [IsDonorOrBeneficiary()]
        if self.action in ("review", "matches"):
            return [IsVerifiedPharmacy()]
        return [permissions.IsAuthenticated()]

    def get_queryset(self):
        queryset = MedicationRequest.objects.select_related(
            "requester__organization_profile", "pharmacy__pharmacy_profile"
        )
        return _scope(queryset, self.request.user, "requester")

    def perform_create(self, serializer):
        serializer.instance = services.create_request(self.request.user, **serializer.validated_data)

    @action(detail=True, methods=["post"])
    def review(self, request, pk=None):
        data = ReviewSerializer(data=request.data)
        data.is_valid(raise_exception=True)
        obj = services.review_request(
            request.user,
            self.get_object(),
            data.validated_data["approve"],
            data.validated_data.get("note", ""),
        )
        return Response(self.get_serializer(obj).data)

    @action(detail=True, methods=["post"])
    def cancel(self, request, pk=None):
        obj = services.cancel_request(request.user, self.get_object())
        return Response(self.get_serializer(obj).data)

    @action(detail=True, methods=["get"])
    def matches(self, request, pk=None):
        queryset = services.request_matches(self.get_object())
        return Response(
            MedicationDonationSerializer(queryset, many=True, context=self.get_serializer_context()).data
        )


class DistributionViewSet(mixins.CreateModelMixin, mixins.ListModelMixin, viewsets.GenericViewSet):
    serializer_class = DistributionSerializer

    def get_permissions(self):
        if self.action == "create":
            return [IsVerifiedPharmacy()]
        return [permissions.IsAuthenticated()]

    def get_queryset(self):
        user = self.request.user
        queryset = Distribution.objects.select_related(
            "donation", "request__requester", "pharmacy__pharmacy_profile"
        )
        if user.is_platform_admin:
            return queryset
        if user.role == "pharmacy":
            return queryset.filter(pharmacy=user)
        return queryset.filter(Q(request__requester=user) | Q(donation__donor=user))

    def perform_create(self, serializer):
        data = serializer.validated_data
        serializer.instance = services.distribute(
            self.request.user, data["donation"], data["request"], data["quantity"], data.get("notes", "")
        )


class PharmacyStatsView(APIView):
    permission_classes = [IsVerifiedPharmacy]

    def get(self, request):
        donations = MedicationDonation.objects.filter(pharmacy=request.user)
        requests = MedicationRequest.objects.filter(pharmacy=request.user)
        soon = timezone.localdate() + timedelta(days=30)
        return Response(
            {
                "pending_donations": donations.filter(status="pending").count(),
                "pending_requests": requests.filter(status="pending").count(),
                "approved_requests": requests.filter(status="approved").count(),
                "stock_items": donations.filter(status="approved").count(),
                "stock_units": donations.filter(status="approved").aggregate(total=Sum("quantity_remaining"))[
                    "total"
                ]
                or 0,
                "expiring_soon": donations.filter(status="approved", expiry_date__lte=soon).count(),
                "distributions": Distribution.objects.filter(pharmacy=request.user).aggregate(
                    count=Count("id"), units=Sum("quantity")
                ),
            }
        )
