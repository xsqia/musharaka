from django.db import transaction
from django.db.models import Count
from django.utils import timezone

from apps.notifications.realtime import push_to_user
from common.exceptions import DomainError

from .models import Conversation, Message


def get_or_create_direct(user_a, user_b, subject=""):
    if user_a.pk == user_b.pk:
        raise DomainError("لا يمكنك بدء محادثة مع نفسك.")
    # Count all participants first, then narrow to conversations holding both users:
    # annotating after the participant filters would only count the filtered join.
    existing = (
        Conversation.objects.annotate(n=Count("participants", distinct=True))
        .filter(n=2, participants=user_a)
        .filter(participants=user_b)
        .first()
    )
    if existing:
        return existing, False
    with transaction.atomic():
        conversation = Conversation.objects.create(subject=subject)
        conversation.participants.add(user_a, user_b)
    return conversation, True


def send_message(conversation, sender, body="", attachment=None):
    body = (body or "").strip()
    if not body and not attachment:
        raise DomainError("لا يمكن إرسال رسالة فارغة.")
    if not conversation.participants.filter(pk=sender.pk).exists():
        raise DomainError("لست مشاركاً في هذه المحادثة.")
    message = Message.objects.create(
        conversation=conversation, sender=sender, body=body, attachment=attachment
    )
    Conversation.objects.filter(pk=conversation.pk).update(updated_at=timezone.now())

    from .serializers import MessageSerializer

    payload = MessageSerializer(message).data
    for user_id in conversation.participants.exclude(pk=sender.pk).values_list("pk", flat=True):
        push_to_user(user_id, "chat.message", payload)
    return message


def mark_read(conversation, user):
    return conversation.messages.exclude(sender=user).filter(is_read=False).update(is_read=True)
