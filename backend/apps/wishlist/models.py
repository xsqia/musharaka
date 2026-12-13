from django.conf import settings
from django.core.validators import MaxValueValidator, MinValueValidator
from django.db import models


class WishlistItem(models.Model):
    """Something a user is waiting for; they get notified when it shows up nearby."""

    user = models.ForeignKey(settings.AUTH_USER_MODEL, on_delete=models.CASCADE, related_name="wishlist")
    category = models.ForeignKey(
        "resources.Category",
        on_delete=models.CASCADE,
        null=True,
        blank=True,
        help_text="فارغ = أي تصنيف (يشمل الأدوية)",
    )
    keyword = models.CharField(max_length=200, blank=True)
    radius_km = models.PositiveIntegerField(
        default=10, validators=[MinValueValidator(1), MaxValueValidator(100)]
    )
    is_active = models.BooleanField(default=True)
    created_at = models.DateTimeField(auto_now_add=True)

    class Meta:
        ordering = ["-created_at"]

    def __str__(self):
        return self.keyword or str(self.category)

    def matches_text(self, *texts):
        if not self.keyword:
            return True
        keyword = self.keyword.strip().lower()
        return any(keyword in (text or "").lower() for text in texts)
