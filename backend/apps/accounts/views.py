from rest_framework import generics, permissions, status
from rest_framework.parsers import FormParser, JSONParser, MultiPartParser
from rest_framework.response import Response
from rest_framework.views import APIView
from rest_framework_simplejwt.views import TokenObtainPairView

from apps.notifications.services import notify_admins
from common.geo import filter_nearby, parse_location_params

from .models import User
from .serializers import (
    ChangePasswordSerializer,
    MusharakaTokenSerializer,
    PharmacySerializer,
    ProfileUpdateSerializer,
    RegisterSerializer,
    UserSerializer,
)


class LoginView(TokenObtainPairView):
    serializer_class = MusharakaTokenSerializer
    throttle_scope = "auth"


class RegisterView(generics.CreateAPIView):
    serializer_class = RegisterSerializer
    permission_classes = [permissions.AllowAny]
    parser_classes = [JSONParser, MultiPartParser, FormParser]
    throttle_scope = "auth"

    def create(self, request, *args, **kwargs):
        serializer = self.get_serializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        user = serializer.save()
        if not user.is_verified:
            notify_admins(
                kind="verification",
                title="طلب توثيق جديد",
                body=f"{user.display_name} سجّل كـ{user.get_role_display()} وينتظر التوثيق.",
                data={"user_id": user.id},
            )
        return Response(UserSerializer(user, context={"request": request}).data, status=201)


class MeView(generics.RetrieveUpdateAPIView):
    parser_classes = [JSONParser, MultiPartParser, FormParser]

    def get_object(self):
        return self.request.user

    def get_serializer_class(self):
        return UserSerializer if self.request.method == "GET" else ProfileUpdateSerializer

    def update(self, request, *args, **kwargs):
        super().update(request, *args, **kwargs)
        return Response(UserSerializer(request.user, context={"request": request}).data)


class ChangePasswordView(APIView):
    def post(self, request):
        serializer = ChangePasswordSerializer(data=request.data, context={"request": request})
        serializer.is_valid(raise_exception=True)
        request.user.set_password(serializer.validated_data["new_password"])
        request.user.save(update_fields=["password"])
        return Response(status=status.HTTP_204_NO_CONTENT)


class PharmacyListView(generics.ListAPIView):
    """Verified pharmacies, nearest first when ``lat``/``lng`` are given."""

    serializer_class = PharmacySerializer
    search_fields = ["pharmacy_profile__pharmacy_name", "address"]

    def get_queryset(self):
        queryset = User.objects.filter(
            role=User.Role.PHARMACY, is_verified=True, is_active=True
        ).select_related("pharmacy_profile")
        point, radius = parse_location_params(self.request.query_params)
        if point is not None:
            return filter_nearby(queryset, point, radius)
        return queryset.order_by("pharmacy_profile__pharmacy_name")
