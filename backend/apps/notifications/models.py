from django.conf import settings
from django.db import models


class Notification(models.Model):
    class Kind(models.TextChoices):
        VERIFICATION = "verification", "توثيق"
        MEDICATION = "medication", "دواء"
        RESOURCE = "resource", "مورد"
        WISHLIST = "wishlist", "قائمة الأمنيات"
        CHAT = "chat", "محادثة"
        SYSTEM = "system", "النظام"

    user = models.ForeignKey(settings.AUTH_USER_MODEL, on_delete=models.CASCADE, related_name="notifications")
    kind = models.CharField(max_length=20, choices=Kind.choices, default=Kind.SYSTEM)
    title = models.CharField(max_length=150)
    body = models.TextField()
    data = models.JSONField(default=dict, blank=True)
    is_read = models.BooleanField(default=False)
    created_at = models.DateTimeField(auto_now_add=True)

    class Meta:
        ordering = ["-created_at"]
        indexes = [models.Index(fields=["user", "is_read"])]

    def __str__(self):
        return f"{self.user_id}: {self.title}"
