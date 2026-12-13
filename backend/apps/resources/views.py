from django.db.models import Q
from rest_framework import mixins, permissions, viewsets
from rest_framework.decorators import action
from rest_framework.exceptions import PermissionDenied
from rest_framework.parsers import FormParser, JSONParser, MultiPartParser
from rest_framework.response import Response

from common.exceptions import DomainError
from common.geo import filter_nearby, parse_location_params
from common.permissions import IsAdminRole, IsDonorOrBeneficiary, ReadOnlyOrAdmin

from . import services
from .filters import ResourceDonationFilter, ResourceRequestFilter
from .models import Category, ResourceDonation, ResourceRequest
from .serializers import (
    CategorySerializer,
    ResourceDonationSerializer,
    ResourceRequestSerializer,
    ReviewSerializer,
)


class CategoryViewSet(viewsets.ModelViewSet):
    serializer_class = CategorySerializer
    permission_classes = [ReadOnlyOrAdmin]
    pagination_class = None

    def get_queryset(self):
        if self.request.user.is_platform_admin:
            return Category.objects.all()
        return Category.objects.filter(is_active=True)


class LocationAwareMixin:
    """Applies ``?lat=&lng=&radius=`` to the queryset when present."""

    def apply_location(self, queryset):
        point, radius = parse_location_params(self.request.query_params)
        if point is not None:
            return filter_nearby(queryset, point, radius)
        return queryset


class ResourceDonationViewSet(
    LocationAwareMixin,
    mixins.CreateModelMixin,
    mixins.ListModelMixin,
    mixins.RetrieveModelMixin,
    mixins.UpdateModelMixin,
    viewsets.GenericViewSet,
):
    """Browse nearby donations; ``?scope=mine`` (my donations) or ``?scope=reserved`` (my reservations)."""

    serializer_class = ResourceDonationSerializer
    filterset_class = ResourceDonationFilter
    search_fields = ["title", "description"]
    parser_classes = [JSONParser, MultiPartParser, FormParser]

    def get_permissions(self):
        if self.action == "create":
            return [IsDonorOrBeneficiary()]
        if self.action == "review":
            return [IsAdminRole()]
        return [permissions.IsAuthenticated()]

    def get_queryset(self):
        user = self.request.user
        queryset = ResourceDonation.objects.select_related(
            "donor__pharmacy_profile",
            "donor__organization_profile",
            "reserved_by",
            "category",
        )
        scope = self.request.query_params.get("scope")
        if scope == "mine":
            queryset = queryset.filter(donor=user)
        elif scope == "reserved":
            queryset = queryset.filter(reserved_by=user)
        elif not user.is_platform_admin:
            queryset = queryset.filter(
                Q(status=ResourceDonation.Status.AVAILABLE) | Q(donor=user) | Q(reserved_by=user)
            )
        return self.apply_location(queryset) if self.action == "list" else queryset

    def perform_create(self, serializer):
        serializer.instance = services.create_donation(self.request.user, **serializer.validated_data)

    def perform_update(self, serializer):
        donation = serializer.instance
        if donation.donor_id != self.request.user.id:
            raise PermissionDenied("لا يمكنك تعديل تبرع شخص آخر.")
        if donation.status not in (
            ResourceDonation.Status.PENDING_REVIEW,
            ResourceDonation.Status.AVAILABLE,
        ):
            raise DomainError("لا يمكن تعديل التبرع بعد حجزه أو إغلاقه.")
        serializer.save()

    def _transition(self, func, *args):
        donation = func(self.get_object(), self.request.user, *args)
        return Response(self.get_serializer(donation).data)

    @action(detail=True, methods=["post"])
    def reserve(self, request, pk=None):
        return self._transition(services.reserve)

    @action(detail=True, methods=["post"])
    def release(self, request, pk=None):
        return self._transition(services.release)

    @action(detail=True, methods=["post"])
    def complete(self, request, pk=None):
        return self._transition(services.complete)

    @action(detail=True, methods=["post"])
    def cancel(self, request, pk=None):
        return self._transition(services.cancel)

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


class ResourceRequestViewSet(
    LocationAwareMixin,
    mixins.CreateModelMixin,
    mixins.ListModelMixin,
    mixins.RetrieveModelMixin,
    mixins.UpdateModelMixin,
    viewsets.GenericViewSet,
):
    """Open requests from the community; ``?scope=mine`` for my own requests."""

    serializer_class = ResourceRequestSerializer
    filterset_class = ResourceRequestFilter
    search_fields = ["title", "description"]

    def get_permissions(self):
        if self.action == "create":
            return [IsDonorOrBeneficiary()]
        return [permissions.IsAuthenticated()]

    def get_queryset(self):
        user = self.request.user
        queryset = ResourceRequest.objects.select_related("requester", "category")
        if self.request.query_params.get("scope") == "mine":
            queryset = queryset.filter(requester=user)
        elif not user.is_platform_admin:
            queryset = queryset.filter(Q(status=ResourceRequest.Status.OPEN) | Q(requester=user))
        return self.apply_location(queryset) if self.action == "list" else queryset

    def perform_create(self, serializer):
        serializer.save(requester=self.request.user)

    def perform_update(self, serializer):
        resource_request = serializer.instance
        if resource_request.requester_id != self.request.user.id:
            raise PermissionDenied("لا يمكنك تعديل طلب شخص آخر.")
        if resource_request.status != ResourceRequest.Status.OPEN:
            raise DomainError("لا يمكن تعديل طلب مغلق.")
        serializer.save()

    @action(detail=True, methods=["get"])
    def matches(self, request, pk=None):
        queryset = services.request_matches(self.get_object())
        page = self.paginate_queryset(queryset)
        return self.get_paginated_response(
            ResourceDonationSerializer(page, many=True, context=self.get_serializer_context()).data
        )

    @action(detail=True, methods=["post"])
    def fulfill(self, request, pk=None):
        obj = services.close_request(self.get_object(), request.user, fulfilled=True)
        return Response(self.get_serializer(obj).data)

    @action(detail=True, methods=["post"])
    def cancel(self, request, pk=None):
        obj = services.close_request(self.get_object(), request.user, fulfilled=False)
        return Response(self.get_serializer(obj).data)
