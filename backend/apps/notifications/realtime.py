"""Push events to a user's open WebSocket (if any)."""

from asgiref.sync import async_to_sync
from channels.layers import get_channel_layer
from django.db import transaction


def user_group(user_id):
    return f"user_{user_id}"


def push_to_user(user_id, event_type, payload):
    """Send after the current transaction commits so clients never see rolled-back data."""

    def _send():
        layer = get_channel_layer()
        if layer is None:
            return
        async_to_sync(layer.group_send)(
            user_group(user_id), {"type": "push.event", "event": event_type, "payload": payload}
        )

    transaction.on_commit(_send)
