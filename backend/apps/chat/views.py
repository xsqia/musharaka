from django.db.models import Count, Q
from rest_framework import mixins, status, viewsets
from rest_framework.decorators import action
from rest_framework.parsers import FormParser, JSONParser, MultiPartParser
from rest_framework.response import Response

from . import services
from .serializers import ConversationSerializer, MessageSerializer, StartConversationSerializer


class ConversationViewSet(mixins.ListModelMixin, mixins.RetrieveModelMixin, viewsets.GenericViewSet):
    serializer_class = ConversationSerializer
    parser_classes = [JSONParser, MultiPartParser, FormParser]

    def get_queryset(self):
        user = self.request.user
        return (
            user.conversations.prefetch_related(
                "participants__pharmacy_profile", "participants__organization_profile"
            )
            .annotate(
                unread_count=Count("messages", filter=Q(messages__is_read=False) & ~Q(messages__sender=user))
            )
            .order_by("-updated_at")
        )

    def create(self, request):
        serializer = StartConversationSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        conversation, created = services.get_or_create_direct(
            request.user,
            serializer.validated_data["participant"],
            serializer.validated_data.get("subject", ""),
        )
        if serializer.validated_data.get("message"):
            services.send_message(conversation, request.user, serializer.validated_data["message"])
        conversation = self.get_queryset().get(pk=conversation.pk)
        return Response(
            self.get_serializer(conversation).data,
            status=status.HTTP_201_CREATED if created else status.HTTP_200_OK,
        )

    @action(detail=True, methods=["get", "post"])
    def messages(self, request, pk=None):
        conversation = self.get_object()
        if request.method == "POST":
            message = services.send_message(
                conversation,
                request.user,
                request.data.get("body", ""),
                request.FILES.get("attachment"),
            )
            return Response(
                MessageSerializer(message, context={"request": request}).data,
                status=status.HTTP_201_CREATED,
            )
        page = self.paginate_queryset(conversation.messages.all())
        serializer = MessageSerializer(page, many=True, context={"request": request})
        return self.get_paginated_response(serializer.data)

    @action(detail=True, methods=["post"])
    def read(self, request, pk=None):
        return Response({"updated": services.mark_read(self.get_object(), request.user)})
