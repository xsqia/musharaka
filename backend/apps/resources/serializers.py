from rest_framework import serializers

from apps.accounts.serializers import PublicUserSerializer
from common.geo import LatLngField, distance_km

from .models import Category, ResourceDonation, ResourceRequest


class CategorySerializer(serializers.ModelSerializer):
    class Meta:
        model = Category
        fields = ["id", "name", "icon", "requires_review", "is_active"]


class ResourceDonationSerializer(serializers.ModelSerializer):
    donor = PublicUserSerializer(read_only=True)
    reserved_by = PublicUserSerializer(read_only=True)
    category = serializers.PrimaryKeyRelatedField(queryset=Category.objects.filter(is_active=True))
    category_name = serializers.CharField(source="category.name", read_only=True)
    location = LatLngField()
    distance_km = serializers.SerializerMethodField()
    status_display = serializers.CharField(source="get_status_display", read_only=True)

    class Meta:
        model = ResourceDonation
        fields = [
            "id",
            "donor",
            "category",
            "category_name",
            "title",
            "description",
            "quantity",
            "condition",
            "image",
            "location",
            "address",
            "status",
            "status_display",
            "reserved_by",
            "reserved_at",
            "review_note",
            "distance_km",
            "created_at",
            "updated_at",
        ]
        read_only_fields = ["status", "reserved_at", "review_note", "created_at", "updated_at"]

    def get_distance_km(self, obj):
        return distance_km(obj)


class ResourceRequestSerializer(serializers.ModelSerializer):
    requester = PublicUserSerializer(read_only=True)
    category = serializers.PrimaryKeyRelatedField(queryset=Category.objects.filter(is_active=True))
    category_name = serializers.CharField(source="category.name", read_only=True)
    location = LatLngField()
    distance_km = serializers.SerializerMethodField()
    status_display = serializers.CharField(source="get_status_display", read_only=True)

    class Meta:
        model = ResourceRequest
        fields = [
            "id",
            "requester",
            "category",
            "category_name",
            "title",
            "description",
            "quantity",
            "urgency",
            "location",
            "address",
            "radius_km",
            "status",
            "status_display",
            "distance_km",
            "created_at",
            "updated_at",
        ]
        read_only_fields = ["status", "created_at", "updated_at"]

    def get_distance_km(self, obj):
        return distance_km(obj)


class ReviewSerializer(serializers.Serializer):
    approve = serializers.BooleanField()
    note = serializers.CharField(max_length=255, required=False, allow_blank=True)
