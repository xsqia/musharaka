import django_filters

from .models import ResourceDonation, ResourceRequest


class ResourceDonationFilter(django_filters.FilterSet):
    class Meta:
        model = ResourceDonation
        fields = ["category", "status", "condition"]


class ResourceRequestFilter(django_filters.FilterSet):
    class Meta:
        model = ResourceRequest
        fields = ["category", "status", "urgency"]
