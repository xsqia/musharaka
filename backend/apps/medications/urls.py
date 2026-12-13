from django.urls import path
from rest_framework.routers import DefaultRouter

from . import views

router = DefaultRouter()
router.register("donations", views.MedicationDonationViewSet, basename="medication-donation")
router.register("requests", views.MedicationRequestViewSet, basename="medication-request")
router.register("distributions", views.DistributionViewSet, basename="distribution")

urlpatterns = [path("pharmacy-stats/", views.PharmacyStatsView.as_view(), name="pharmacy-stats")]
urlpatterns += router.urls
