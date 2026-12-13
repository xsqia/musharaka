from django.contrib.auth import password_validation
from django.db import transaction
from rest_framework import serializers
from rest_framework_simplejwt.serializers import TokenObtainPairSerializer

from common.geo import LatLngField, distance_km

from .models import OrganizationProfile, PharmacyProfile, User


class PharmacyProfileSerializer(serializers.ModelSerializer):
    class Meta:
        model = PharmacyProfile
        fields = ["pharmacy_name", "license_number", "license_file", "working_hours"]


class OrganizationProfileSerializer(serializers.ModelSerializer):
    class Meta:
        model = OrganizationProfile
        fields = ["name", "license_number", "license_file", "description"]


class UserSerializer(serializers.ModelSerializer):
    location = LatLngField(required=False, allow_null=True)
    display_name = serializers.CharField(read_only=True)
    pharmacy_profile = PharmacyProfileSerializer(read_only=True)
    organization_profile = OrganizationProfileSerializer(read_only=True)

    class Meta:
        model = User
        fields = [
            "id",
            "email",
            "first_name",
            "last_name",
            "display_name",
            "role",
            "phone",
            "address",
            "location",
            "avatar",
            "is_verified",
            "verification_note",
            "is_active",
            "date_joined",
            "pharmacy_profile",
            "organization_profile",
        ]
        read_only_fields = [
            "id",
            "email",
            "role",
            "is_verified",
            "verification_note",
            "is_active",
            "date_joined",
        ]


class PublicUserSerializer(serializers.ModelSerializer):
    """What other users may see about someone."""

    display_name = serializers.CharField(read_only=True)

    class Meta:
        model = User
        fields = ["id", "display_name", "role", "is_verified", "avatar"]


class RegisterSerializer(serializers.Serializer):
    email = serializers.EmailField()
    password = serializers.CharField(write_only=True, min_length=8)
    first_name = serializers.CharField(max_length=150)
    last_name = serializers.CharField(max_length=150, required=False, allow_blank=True)
    phone = serializers.CharField(max_length=30, required=False, allow_blank=True)
    address = serializers.CharField(max_length=255, required=False, allow_blank=True)
    location = LatLngField(required=False, allow_null=True)
    role = serializers.ChoiceField(choices=[User.Role.INDIVIDUAL, User.Role.PHARMACY, User.Role.ORGANIZATION])
    # Pharmacy / organization specific
    organization_name = serializers.CharField(max_length=150, required=False, allow_blank=True)
    license_number = serializers.CharField(max_length=100, required=False, allow_blank=True)
    license_file = serializers.FileField(required=False, allow_null=True)
    working_hours = serializers.CharField(max_length=100, required=False, allow_blank=True)

    def validate_email(self, value):
        value = value.lower()
        if User.objects.filter(email=value).exists():
            raise serializers.ValidationError("هذا البريد مسجّل مسبقاً.")
        return value

    def validate(self, attrs):
        role = attrs["role"]
        password_validation.validate_password(
            attrs["password"], User(email=attrs["email"], first_name=attrs["first_name"])
        )
        if role in (User.Role.PHARMACY, User.Role.ORGANIZATION):
            errors = {}
            if not attrs.get("organization_name"):
                errors["organization_name"] = "الاسم مطلوب للصيدليات والجمعيات."
            if not attrs.get("license_number"):
                errors["license_number"] = "رقم الترخيص مطلوب للصيدليات والجمعيات."
            if not attrs.get("location"):
                errors["location"] = "الموقع مطلوب للصيدليات والجمعيات."
            license_number = attrs.get("license_number")
            if license_number and (
                PharmacyProfile.objects.filter(license_number=license_number).exists()
                or OrganizationProfile.objects.filter(license_number=license_number).exists()
            ):
                errors["license_number"] = "رقم الترخيص مستخدم مسبقاً."
            if errors:
                raise serializers.ValidationError(errors)
        return attrs

    @transaction.atomic
    def create(self, validated_data):
        role = validated_data["role"]
        profile_fields = {
            key: validated_data.pop(key, None)
            for key in ("organization_name", "license_number", "license_file", "working_hours")
        }
        password = validated_data.pop("password")
        user = User.objects.create_user(
            password=password,
            # Individuals are trusted immediately; pharmacies and charities wait for an admin.
            is_verified=role == User.Role.INDIVIDUAL,
            **validated_data,
        )
        if role == User.Role.PHARMACY:
            PharmacyProfile.objects.create(
                user=user,
                pharmacy_name=profile_fields["organization_name"],
                license_number=profile_fields["license_number"],
                license_file=profile_fields["license_file"],
                working_hours=profile_fields["working_hours"] or "",
            )
        elif role == User.Role.ORGANIZATION:
            OrganizationProfile.objects.create(
                user=user,
                name=profile_fields["organization_name"],
                license_number=profile_fields["license_number"],
                license_file=profile_fields["license_file"],
            )
        return user


class ProfileUpdateSerializer(serializers.ModelSerializer):
    location = LatLngField(required=False, allow_null=True)
    working_hours = serializers.CharField(required=False, allow_blank=True, write_only=True)
    description = serializers.CharField(required=False, allow_blank=True, write_only=True)

    class Meta:
        model = User
        fields = [
            "first_name",
            "last_name",
            "phone",
            "address",
            "location",
            "avatar",
            "working_hours",
            "description",
        ]

    def update(self, instance, validated_data):
        working_hours = validated_data.pop("working_hours", None)
        description = validated_data.pop("description", None)
        instance = super().update(instance, validated_data)
        if working_hours is not None and hasattr(instance, "pharmacy_profile"):
            instance.pharmacy_profile.working_hours = working_hours
            instance.pharmacy_profile.save(update_fields=["working_hours", "updated_at"])
        if description is not None and hasattr(instance, "organization_profile"):
            instance.organization_profile.description = description
            instance.organization_profile.save(update_fields=["description", "updated_at"])
        return instance


class ChangePasswordSerializer(serializers.Serializer):
    old_password = serializers.CharField(write_only=True)
    new_password = serializers.CharField(write_only=True, min_length=8)

    def validate_old_password(self, value):
        if not self.context["request"].user.check_password(value):
            raise serializers.ValidationError("كلمة المرور الحالية غير صحيحة.")
        return value

    def validate_new_password(self, value):
        password_validation.validate_password(value, self.context["request"].user)
        return value


class PharmacySerializer(serializers.ModelSerializer):
    """Public card of a verified pharmacy, used when choosing where to donate."""

    pharmacy_name = serializers.CharField(source="pharmacy_profile.pharmacy_name")
    working_hours = serializers.CharField(source="pharmacy_profile.working_hours")
    location = LatLngField(read_only=True)
    distance_km = serializers.SerializerMethodField()

    class Meta:
        model = User
        fields = ["id", "pharmacy_name", "address", "phone", "working_hours", "location", "distance_km"]

    def get_distance_km(self, obj):
        return distance_km(obj)


class MusharakaTokenSerializer(TokenObtainPairSerializer):
    default_error_messages = {
        "no_active_account": "البريد الإلكتروني أو كلمة المرور غير صحيحة، أو الحساب موقوف."
    }

    @classmethod
    def get_token(cls, user):
        token = super().get_token(user)
        token["role"] = user.role
        token["is_verified"] = user.is_verified
        return token

    def validate(self, attrs):
        attrs[self.username_field] = attrs[self.username_field].lower()
        data = super().validate(attrs)
        data["user"] = UserSerializer(self.user, context=self.context).data
        return data
