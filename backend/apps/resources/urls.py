from rest_framework.routers import DefaultRouter

from . import views

router = DefaultRouter()
router.register("categories", views.CategoryViewSet, basename="category")
router.register("resource-donations", views.ResourceDonationViewSet, basename="resource-donation")
router.register("resource-requests", views.ResourceRequestViewSet, basename="resource-request")
urlpatterns = router.urls
