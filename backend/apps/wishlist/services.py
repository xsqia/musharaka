"""Match new donations against users' wishlists and notify them."""

from django.contrib.gis.db.models.functions import Distance
from django.db.models import F, Q

from apps.notifications.models import Notification
from apps.notifications.services import notify

from .models import WishlistItem


def _nearby_items(point, exclude_user):
    return (
        WishlistItem.objects.filter(is_active=True, user__is_active=True, user__location__isnull=False)
        .exclude(user=exclude_user)
        .select_related("user")
        .annotate(distance_m=Distance("user__location", point))
        .filter(distance_m__lte=F("radius_km") * 1000)
    )


def _notify_once(items, title, body, data):
    notified = set()
    for item in items:
        if item.user_id in notified:
            continue
        notified.add(item.user_id)
        notify(item.user, Notification.Kind.WISHLIST, title, body, data)
    return notified


def match_resource_donation(donation):
    items = _nearby_items(donation.location, donation.donor).filter(
        Q(category__isnull=True) | Q(category=donation.category)
    )
    matching = [i for i in items if i.matches_text(donation.title, donation.description)]
    return _notify_once(
        matching,
        "شيء من قائمة أمنياتك صار متاحاً",
        f"«{donation.title}» متاح بالقرب منك.",
        {"resource_donation_id": donation.id},
    )


def match_medication_donation(donation):
    """Medicines only match wishlist items without a category and with a keyword."""
    items = (
        _nearby_items(donation.pharmacy.location, donation.donor)
        .filter(category__isnull=True)
        .exclude(keyword="")
    )
    matching = [i for i in items if i.matches_text(donation.medication_name)]
    return _notify_once(
        matching,
        "دواء من قائمة أمنياتك صار متاحاً",
        f"«{donation.medication_name}» متوفر في {donation.pharmacy.display_name}.",
        {"medication_donation_id": donation.id},
    )
