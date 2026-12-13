from django.conf import settings
from django.core.validators import MinValueValidator
from django.db import models

from common.models import TimeStampedModel


class DosageForm(models.TextChoices):
    TABLET = "tablet", "حبوب"
    CAPSULE = "capsule", "كبسولات"
    SYRUP = "syrup", "شراب"
    INJECTION = "injection", "حقن"
    CREAM = "cream", "مرهم / كريم"
    DROPS = "drops", "قطرة"
    INHALER = "inhaler", "بخاخ"
    OTHER = "other", "أخرى"


class Urgency(models.TextChoices):
    LOW = "low", "عادي"
    MEDIUM = "medium", "متوسط"
    HIGH = "high", "عاجل"


class MedicationDonation(TimeStampedModel):
    """A medicine handed to a verified pharmacy, which checks it before it can be given out."""

    class Status(models.TextChoices):
        PENDING = "pending", "بانتظار مراجعة الصيدلية"
        APPROVED = "approved", "مقبول ومتاح"
        REJECTED = "rejected", "مرفوض"
        DISTRIBUTED = "distributed", "تم توزيعه بالكامل"
        EXPIRED = "expired", "منتهي الصلاحية"
        CANCELLED = "cancelled", "ملغى"

    donor = models.ForeignKey(
        settings.AUTH_USER_MODEL, on_delete=models.CASCADE, related_name="medication_donations"
    )
    pharmacy = models.ForeignKey(
        settings.AUTH_USER_MODEL, on_delete=models.PROTECT, related_name="received_medications"
    )
    medication_name = models.CharField(max_length=200)
    dosage = models.CharField(max_length=100, help_text="مثال: 500mg")
    form = models.CharField(max_length=20, choices=DosageForm.choices, default=DosageForm.TABLET)
    quantity = models.PositiveIntegerField(validators=[MinValueValidator(1)])
    quantity_remaining = models.PositiveIntegerField(default=0)
    expiry_date = models.DateField()
    storage_condition = models.CharField(max_length=200, blank=True)
    notes = models.TextField(blank=True)
    image = models.ImageField(upload_to="medications/", null=True, blank=True)
    status = models.CharField(max_length=20, choices=Status.choices, default=Status.PENDING)
    review_note = models.CharField(max_length=255, blank=True)
    reviewed_at = models.DateTimeField(null=True, blank=True)

    class Meta(TimeStampedModel.Meta):
        indexes = [models.Index(fields=["pharmacy", "status"])]

    def __str__(self):
        return f"{self.medication_name} {self.dosage}"


class MedicationRequest(TimeStampedModel):
    class Status(models.TextChoices):
        PENDING = "pending", "بانتظار مراجعة الصيدلية"
        APPROVED = "approved", "مقبول بانتظار التوفر"
        REJECTED = "rejected", "مرفوض"
        FULFILLED = "fulfilled", "تم التسليم"
        CANCELLED = "cancelled", "ملغى"

    requester = models.ForeignKey(
        settings.AUTH_USER_MODEL, on_delete=models.CASCADE, related_name="medication_requests"
    )
    pharmacy = models.ForeignKey(
        settings.AUTH_USER_MODEL, on_delete=models.PROTECT, related_name="medication_requests_received"
    )
    medication_name = models.CharField(max_length=200)
    dosage = models.CharField(max_length=100, blank=True)
    quantity = models.PositiveIntegerField(validators=[MinValueValidator(1)])
    quantity_fulfilled = models.PositiveIntegerField(default=0)
    reason = models.TextField()
    prescription = models.ImageField(upload_to="prescriptions/", null=True, blank=True)
    urgency = models.CharField(max_length=10, choices=Urgency.choices, default=Urgency.MEDIUM)
    status = models.CharField(max_length=20, choices=Status.choices, default=Status.PENDING)
    review_note = models.CharField(max_length=255, blank=True)
    reviewed_at = models.DateTimeField(null=True, blank=True)

    class Meta(TimeStampedModel.Meta):
        indexes = [models.Index(fields=["pharmacy", "status"])]

    def __str__(self):
        return f"{self.medication_name} × {self.quantity}"

    @property
    def quantity_outstanding(self):
        return self.quantity - self.quantity_fulfilled


class Distribution(models.Model):
    """A pharmacy handing (part of) a donation to an approved request."""

    pharmacy = models.ForeignKey(
        settings.AUTH_USER_MODEL, on_delete=models.PROTECT, related_name="distributions"
    )
    donation = models.ForeignKey(MedicationDonation, on_delete=models.PROTECT, related_name="distributions")
    request = models.ForeignKey(MedicationRequest, on_delete=models.PROTECT, related_name="distributions")
    quantity = models.PositiveIntegerField(validators=[MinValueValidator(1)])
    notes = models.TextField(blank=True)
    created_at = models.DateTimeField(auto_now_add=True)

    class Meta:
        ordering = ["-created_at"]

    def __str__(self):
        return f"{self.donation} → {self.request.requester} ({self.quantity})"
