from django.contrib import admin
from django.contrib.gis.admin import GISModelAdmin

from .models import Category, ResourceDonation, ResourceRequest


@admin.register(Category)
class CategoryAdmin(admin.ModelAdmin):
    list_display = ["name", "icon", "requires_review", "is_active"]


@admin.register(ResourceDonation)
class ResourceDonationAdmin(GISModelAdmin):
    list_display = ["title", "donor", "category", "status", "created_at"]
    list_filter = ["status", "category"]
    search_fields = ["title", "description"]


@admin.register(ResourceRequest)
class ResourceRequestAdmin(GISModelAdmin):
    list_display = ["title", "requester", "category", "urgency", "status", "created_at"]
    list_filter = ["status", "urgency", "category"]
