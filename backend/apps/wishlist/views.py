from rest_framework import viewsets

from .serializers import WishlistItemSerializer


class WishlistViewSet(viewsets.ModelViewSet):
    serializer_class = WishlistItemSerializer

    def get_queryset(self):
        return self.request.user.wishlist.select_related("category")

    def perform_create(self, serializer):
        serializer.save(user=self.request.user)
