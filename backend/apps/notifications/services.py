from django.contrib.auth import get_user_model
from django.db.models import Q

from .models import Notification
from .realtime import push_to_user


def notify(user, kind, title, body, data=None):
    notification = Notification.objects.create(user=user, kind=kind, title=title, body=body, data=data or {})
    from .serializers import NotificationSerializer

    push_to_user(user.id, "notification", NotificationSerializer(notification).data)
    return notification


def notify_admins(kind, title, body, data=None):
    User = get_user_model()
    admins = User.objects.filter(is_active=True).filter(
        Q(is_superuser=True) | Q(is_staff=True) | Q(role=User.Role.ADMIN)
    )
    return [notify(admin, kind, title, body, data) for admin in admins]
