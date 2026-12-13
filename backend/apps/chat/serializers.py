from django.contrib.auth import get_user_model
from rest_framework import serializers

from apps.accounts.serializers import PublicUserSerializer

from .models import Conversation, Message


class MessageSerializer(serializers.ModelSerializer):
    class Meta:
        model = Message
        fields = ["id", "conversation", "sender", "body", "attachment", "is_read", "created_at"]
        read_only_fields = ["id", "conversation", "sender", "is_read", "created_at"]


class ConversationSerializer(serializers.ModelSerializer):
    participants = PublicUserSerializer(many=True, read_only=True)
    last_message = serializers.SerializerMethodField()
    unread_count = serializers.IntegerField(read_only=True, default=0)

    class Meta:
        model = Conversation
        fields = ["id", "subject", "participants", "last_message", "unread_count", "updated_at"]

    def get_last_message(self, obj):
        message = obj.messages.first()
        return MessageSerializer(message, context=self.context).data if message else None


class StartConversationSerializer(serializers.Serializer):
    participant = serializers.PrimaryKeyRelatedField(queryset=get_user_model().objects.filter(is_active=True))
    subject = serializers.CharField(max_length=200, required=False, allow_blank=True)
    message = serializers.CharField(required=False, allow_blank=True)
