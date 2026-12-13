from django.contrib.auth.models import AbstractUser, BaseUserManager
from django.contrib.gis.db import models

from common.models import TimeStampedModel


class UserManager(BaseUserManager):
    use_in_migrations = True

    def _create_user(self, email, password, **extra_fields):
        if not email:
            raise ValueError("البريد الإلكتروني مطلوب")
        email = self.normalize_email(email).lower()
        user = self.model(email=email, **extra_fields)
        user.set_password(password)
        user.save(using=self._db)
        return user

    def create_user(self, email, password=None, **extra_fields):
        extra_fields.setdefault("is_staff", False)
        extra_fields.setdefault("is_superuser", False)
        return self._create_user(email, password, **extra_fields)

    def create_superuser(self, email, password=None, **extra_fields):
        extra_fields.setdefault("is_staff", True)
        extra_fields.setdefault("is_superuser", True)
        extra_fields.setdefault("role", User.Role.ADMIN)
        extra_fields.setdefault("is_verified", True)
        return self._create_user(email, password, **extra_fields)


class User(AbstractUser):
    class Role(models.TextChoices):
        INDIVIDUAL = "individual", "فرد"
        PHARMACY = "pharmacy", "صيدلية"
        ORGANIZATION = "organization", "جمعية خيرية"
        ADMIN = "admin", "مدير"

    username = None
    email = models.EmailField("البريد الإلكتروني", unique=True)
    role = models.CharField(max_length=20, choices=Role.choices, default=Role.INDIVIDUAL)
    phone = models.CharField(max_length=30, blank=True)
    address = models.CharField(max_length=255, blank=True)
    location = models.PointField(geography=True, srid=4326, null=True, blank=True)
    avatar = models.ImageField(upload_to="avatars/", null=True, blank=True)
    is_verified = models.BooleanField(default=False)
    verification_note = models.CharField(max_length=255, blank=True)

    USERNAME_FIELD = "email"
    REQUIRED_FIELDS = ["first_name", "last_name"]

    objects = UserManager()

    class Meta:
        ordering = ["-date_joined"]

    def __str__(self):
        return f"{self.display_name} <{self.email}>"

    @property
    def is_platform_admin(self):
        return self.is_superuser or self.is_staff or self.role == self.Role.ADMIN

    @property
    def display_name(self):
        if self.role == self.Role.PHARMACY and hasattr(self, "pharmacy_profile"):
            return self.pharmacy_profile.pharmacy_name
        if self.role == self.Role.ORGANIZATION and hasattr(self, "organization_profile"):
            return self.organization_profile.name
        return self.get_full_name() or self.email


class PharmacyProfile(TimeStampedModel):
    user = models.OneToOneField(
        User, on_delete=models.CASCADE, primary_key=True, related_name="pharmacy_profile"
    )
    pharmacy_name = models.CharField(max_length=150)
    license_number = models.CharField(max_length=100, unique=True)
    license_file = models.FileField(upload_to="licenses/", null=True, blank=True)
    working_hours = models.CharField(max_length=100, blank=True)

    def __str__(self):
        return self.pharmacy_name


class OrganizationProfile(TimeStampedModel):
    user = models.OneToOneField(
        User, on_delete=models.CASCADE, primary_key=True, related_name="organization_profile"
    )
    name = models.CharField(max_length=150)
    license_number = models.CharField(max_length=100, unique=True)
    license_file = models.FileField(upload_to="licenses/", null=True, blank=True)
    description = models.TextField(blank=True)

    def __str__(self):
        return self.name
