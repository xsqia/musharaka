from django.contrib.auth import get_user_model
from rest_framework import serializers

from apps.accounts.serializers import PublicUserSerializer

from .models import Distribution, MedicationDonation, MedicationRequest

User = get_user_model()


def verified_pharmacies():
    return User.objects.filter(role=User.Role.PHARMACY, is_verified=True, is_active=True)


class PharmacyBriefSerializer(serializers.ModelSerializer):
    display_name = serializers.CharField(read_only=True)

    class Meta:
        model = User
        fields = ["id", "display_name", "address", "phone"]


class MedicationDonationSerializer(serializers.ModelSerializer):
    donor = PublicUserSerializer(read_only=True)
    pharmacy = serializers.PrimaryKeyRelatedField(queryset=verified_pharmacies())
    pharmacy_detail = PharmacyBriefSerializer(source="pharmacy", read_only=True)
    status_display = serializers.CharField(source="get_status_display", read_only=True)
    form_display = serializers.CharField(source="get_form_display", read_only=True)

    class Meta:
        model = MedicationDonation
        fields = [
            "id",
            "donor",
            "pharmacy",
            "pharmacy_detail",
            "medication_name",
            "dosage",
            "form",
            "form_display",
            "quantity",
            "quantity_remaining",
            "expiry_date",
            "storage_condition",
            "notes",
            "image",
            "status",
            "status_display",
            "review_note",
            "reviewed_at",
            "created_at",
        ]
        read_only_fields = [
            "quantity_remaining",
            "status",
            "review_note",
            "reviewed_at",
            "created_at",
        ]


class MedicationRequestSerializer(serializers.ModelSerializer):
    requester = PublicUserSerializer(read_only=True)
    pharmacy = serializers.PrimaryKeyRelatedField(queryset=verified_pharmacies())
    pharmacy_detail = PharmacyBriefSerializer(source="pharmacy", read_only=True)
    status_display = serializers.CharField(source="get_status_display", read_only=True)
    quantity_outstanding = serializers.IntegerField(read_only=True)

    class Meta:
        model = MedicationRequest
        fields = [
            "id",
            "requester",
            "pharmacy",
            "pharmacy_detail",
            "medication_name",
            "dosage",
            "quantity",
            "quantity_fulfilled",
            "quantity_outstanding",
            "reason",
            "prescription",
            "urgency",
            "status",
            "status_display",
            "review_note",
            "reviewed_at",
            "created_at",
        ]
        read_only_fields = ["quantity_fulfilled", "status", "review_note", "reviewed_at", "created_at"]


class DistributionSerializer(serializers.ModelSerializer):
    donation = serializers.PrimaryKeyRelatedField(queryset=MedicationDonation.objects.all())
    request = serializers.PrimaryKeyRelatedField(queryset=MedicationRequest.objects.all())
    medication_name = serializers.CharField(source="donation.medication_name", read_only=True)
    requester = PublicUserSerializer(source="request.requester", read_only=True)
    pharmacy_detail = PharmacyBriefSerializer(source="pharmacy", read_only=True)

    class Meta:
        model = Distribution
        fields = [
            "id",
            "donation",
            "request",
            "medication_name",
            "requester",
            "pharmacy_detail",
            "quantity",
            "notes",
            "created_at",
        ]
        read_only_fields = ["created_at"]


class ReviewSerializer(serializers.Serializer):
    approve = serializers.BooleanField()
    note = serializers.CharField(max_length=255, required=False, allow_blank=True)
