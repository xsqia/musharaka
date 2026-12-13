from django.contrib import admin

from .models import Distribution, MedicationDonation, MedicationRequest


@admin.register(MedicationDonation)
class MedicationDonationAdmin(admin.ModelAdmin):
    list_display = [
        "medication_name",
        "dosage",
        "quantity",
        "quantity_remaining",
        "expiry_date",
        "pharmacy",
        "status",
    ]
    list_filter = ["status", "form"]
    search_fields = ["medication_name"]


@admin.register(MedicationRequest)
class MedicationRequestAdmin(admin.ModelAdmin):
    list_display = [
        "medication_name",
        "quantity",
        "quantity_fulfilled",
        "requester",
        "pharmacy",
        "urgency",
        "status",
    ]
    list_filter = ["status", "urgency"]
    search_fields = ["medication_name"]


@admin.register(Distribution)
class DistributionAdmin(admin.ModelAdmin):
    list_display = ["donation", "request", "quantity", "pharmacy", "created_at"]
