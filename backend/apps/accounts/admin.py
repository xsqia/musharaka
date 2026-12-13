from django.contrib import admin
from django.contrib.auth.admin import UserAdmin as BaseUserAdmin
from django.contrib.gis.admin import GISModelAdmin

from .models import OrganizationProfile, PharmacyProfile, User


class PharmacyInline(admin.StackedInline):
    model = PharmacyProfile
    extra = 0


class OrganizationInline(admin.StackedInline):
    model = OrganizationProfile
    extra = 0


@admin.register(User)
class UserAdmin(BaseUserAdmin, GISModelAdmin):
    ordering = ["-date_joined"]
    list_display = ["email", "display_name", "role", "is_verified", "is_active", "date_joined"]
    list_filter = ["role", "is_verified", "is_active", "is_staff"]
    search_fields = ["email", "first_name", "last_name", "phone"]
    inlines = [PharmacyInline, OrganizationInline]
    actions = ["verify_users"]
    fieldsets = (
        (None, {"fields": ("email", "password")}),
        ("البيانات", {"fields": ("first_name", "last_name", "phone", "address", "location", "avatar")}),
        ("الدور والتوثيق", {"fields": ("role", "is_verified", "verification_note")}),
        ("الصلاحيات", {"fields": ("is_active", "is_staff", "is_superuser", "groups")}),
    )
    add_fieldsets = (
        (None, {"classes": ("wide",), "fields": ("email", "first_name", "role", "password1", "password2")}),
    )

    @admin.action(description="توثيق الحسابات المحددة")
    def verify_users(self, request, queryset):
        queryset.update(is_verified=True)
