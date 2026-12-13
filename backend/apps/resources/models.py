from django.conf import settings
from django.contrib.gis.db import models
from django.core.validators import MaxValueValidator, MinValueValidator

from common.models import TimeStampedModel


class Category(models.Model):
    name = models.CharField(max_length=60, unique=True)
    icon = models.CharField(max_length=40, default="category", help_text="اسم الأيقونة في التطبيق")
    requires_review = models.BooleanField(
        default=False, help_text="تبرعات هذا التصنيف لا تظهر قبل موافقة المدير"
    )
    is_active = models.BooleanField(default=True)

    class Meta:
        ordering = ["name"]
        verbose_name_plural = "categories"

    def __str__(self):
        return self.name


class ResourceDonation(TimeStampedModel):
    class Status(models.TextChoices):
        PENDING_REVIEW = "pending_review", "بانتظار المراجعة"
        AVAILABLE = "available", "متاح"
        RESERVED = "reserved", "محجوز"
        COMPLETED = "completed", "تم التسليم"
        CANCELLED = "cancelled", "ملغى"
        REJECTED = "rejected", "مرفوض"

    class Condition(models.TextChoices):
        NEW = "new", "جديد"
        GOOD = "good", "جيد"
        USED = "used", "مستعمل"

    donor = models.ForeignKey(
        settings.AUTH_USER_MODEL, on_delete=models.CASCADE, related_name="resource_donations"
    )
    category = models.ForeignKey(Category, on_delete=models.PROTECT, related_name="donations")
    title = models.CharField(max_length=200)
    description = models.TextField(blank=True)
    quantity = models.PositiveIntegerField(default=1, validators=[MinValueValidator(1)])
    condition = models.CharField(max_length=10, choices=Condition.choices, default=Condition.GOOD)
    image = models.ImageField(upload_to="resources/", null=True, blank=True)
    location = models.PointField(geography=True, srid=4326)
    address = models.CharField(max_length=255, blank=True)
    status = models.CharField(max_length=20, choices=Status.choices, default=Status.AVAILABLE)
    reserved_by = models.ForeignKey(
        settings.AUTH_USER_MODEL,
        on_delete=models.SET_NULL,
        null=True,
        blank=True,
        related_name="reserved_resources",
    )
    reserved_at = models.DateTimeField(null=True, blank=True)
    review_note = models.CharField(max_length=255, blank=True)

    class Meta(TimeStampedModel.Meta):
        indexes = [models.Index(fields=["status", "category"])]

    def __str__(self):
        return self.title


class ResourceRequest(TimeStampedModel):
    class Status(models.TextChoices):
        OPEN = "open", "مفتوح"
        FULFILLED = "fulfilled", "تمّت تلبيته"
        CANCELLED = "cancelled", "ملغى"

    class Urgency(models.TextChoices):
        LOW = "low", "عادي"
        MEDIUM = "medium", "متوسط"
        HIGH = "high", "عاجل"

    requester = models.ForeignKey(
        settings.AUTH_USER_MODEL, on_delete=models.CASCADE, related_name="resource_requests"
    )
    category = models.ForeignKey(Category, on_delete=models.PROTECT, related_name="requests")
    title = models.CharField(max_length=200)
    description = models.TextField(blank=True)
    quantity = models.PositiveIntegerField(default=1, validators=[MinValueValidator(1)])
    urgency = models.CharField(max_length=10, choices=Urgency.choices, default=Urgency.MEDIUM)
    location = models.PointField(geography=True, srid=4326)
    address = models.CharField(max_length=255, blank=True)
    radius_km = models.PositiveIntegerField(
        default=5, validators=[MinValueValidator(1), MaxValueValidator(100)]
    )
    status = models.CharField(max_length=20, choices=Status.choices, default=Status.OPEN)

    def __str__(self):
        return self.title
