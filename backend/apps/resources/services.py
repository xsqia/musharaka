"""State transitions for non-medical donations and requests.

Views stay thin: they validate input and call these functions, which own the
business rules, notifications and audit trail.
"""

from django.contrib.gis.db.models.functions import Distance
from django.db import transaction
from django.db.models import F
from django.utils import timezone
from rest_framework.exceptions import PermissionDenied

from apps.chat.services import get_or_create_direct
from apps.dashboard.services import log_action
from apps.notifications.models import Notification
from apps.notifications.services import notify, notify_admins
from apps.wishlist.services import match_resource_donation
from common.exceptions import DomainError
from common.geo import filter_nearby

from .models import ResourceDonation, ResourceRequest

Status = ResourceDonation.Status


def _locked(donation):
    return ResourceDonation.objects.select_for_update().get(pk=donation.pk)


def _ensure_status(donation, *allowed):
    if donation.status not in allowed:
        raise DomainError(f"لا يمكن تنفيذ العملية والتبرع بحالة «{donation.get_status_display()}».")


def _became_available(donation):
    match_resource_donation(donation)
    # Each open request has its own radius; only notify when the donation falls inside it.
    requests = (
        ResourceRequest.objects.filter(status=ResourceRequest.Status.OPEN, category=donation.category)
        .exclude(requester=donation.donor)
        .annotate(distance_m=Distance("location", donation.location))
        .filter(distance_m__lte=F("radius_km") * 1000)
        .select_related("requester")
    )
    for request in requests:
        notify(
            request.requester,
            Notification.Kind.RESOURCE,
            "تبرع جديد يطابق طلبك",
            f"«{donation.title}» قد يلبي طلبك «{request.title}».",
            {"resource_donation_id": donation.id, "resource_request_id": request.id},
        )


@transaction.atomic
def create_donation(donor, **data):
    category = data["category"]
    status = Status.PENDING_REVIEW if category.requires_review else Status.AVAILABLE
    donation = ResourceDonation.objects.create(donor=donor, status=status, **data)
    if status == Status.AVAILABLE:
        _became_available(donation)
    else:
        notify_admins(
            Notification.Kind.RESOURCE,
            "تبرع بانتظار المراجعة",
            f"«{donation.title}» في تصنيف «{category.name}» يحتاج موافقة.",
            {"resource_donation_id": donation.id},
        )
    return donation


@transaction.atomic
def review_donation(admin, donation, approve, note=""):
    donation = _locked(donation)
    _ensure_status(donation, Status.PENDING_REVIEW)
    donation.status = Status.AVAILABLE if approve else Status.REJECTED
    donation.review_note = note
    donation.save(update_fields=["status", "review_note", "updated_at"])
    log_action(admin, "approve_resource" if approve else "reject_resource", donation, note=note)
    notify(
        donation.donor,
        Notification.Kind.RESOURCE,
        "تمت الموافقة على تبرعك" if approve else "تم رفض تبرعك",
        f"«{donation.title}»" + (f" — {note}" if note else ""),
        {"resource_donation_id": donation.id},
    )
    if approve:
        _became_available(donation)
    return donation


@transaction.atomic
def reserve(donation, user):
    donation = _locked(donation)
    if donation.donor_id == user.id:
        raise DomainError("لا يمكنك حجز تبرعك الخاص.")
    _ensure_status(donation, Status.AVAILABLE)
    donation.status = Status.RESERVED
    donation.reserved_by = user
    donation.reserved_at = timezone.now()
    donation.save(update_fields=["status", "reserved_by", "reserved_at", "updated_at"])
    conversation, _ = get_or_create_direct(user, donation.donor, subject=donation.title)
    notify(
        donation.donor,
        Notification.Kind.RESOURCE,
        "تم حجز تبرعك",
        f"{user.display_name} حجز «{donation.title}». تواصل معه لترتيب التسليم.",
        {"resource_donation_id": donation.id, "conversation_id": conversation.id},
    )
    return donation


@transaction.atomic
def release(donation, user):
    donation = _locked(donation)
    _ensure_status(donation, Status.RESERVED)
    if user.id not in (donation.donor_id, donation.reserved_by_id):
        raise PermissionDenied("فقط المتبرع أو صاحب الحجز يمكنه إلغاء الحجز.")
    other = donation.reserved_by if user.id == donation.donor_id else donation.donor
    donation.status = Status.AVAILABLE
    donation.reserved_by = None
    donation.reserved_at = None
    donation.save(update_fields=["status", "reserved_by", "reserved_at", "updated_at"])
    notify(
        other,
        Notification.Kind.RESOURCE,
        "تم إلغاء الحجز",
        f"تم إلغاء حجز «{donation.title}».",
        {"resource_donation_id": donation.id},
    )
    return donation


@transaction.atomic
def complete(donation, user):
    donation = _locked(donation)
    if donation.donor_id != user.id:
        raise PermissionDenied("فقط المتبرع يمكنه تأكيد التسليم.")
    _ensure_status(donation, Status.RESERVED)
    donation.status = Status.COMPLETED
    donation.save(update_fields=["status", "updated_at"])
    notify(
        donation.reserved_by,
        Notification.Kind.RESOURCE,
        "تم تأكيد التسليم",
        f"شكراً لاستخدامك مشاركة! تم تسليم «{donation.title}».",
        {"resource_donation_id": donation.id},
    )
    return donation


@transaction.atomic
def cancel(donation, user):
    donation = _locked(donation)
    if donation.donor_id != user.id:
        raise PermissionDenied("فقط المتبرع يمكنه إلغاء التبرع.")
    _ensure_status(donation, Status.PENDING_REVIEW, Status.AVAILABLE, Status.RESERVED)
    reserved_by = donation.reserved_by
    donation.status = Status.CANCELLED
    donation.save(update_fields=["status", "updated_at"])
    if reserved_by:
        notify(
            reserved_by,
            Notification.Kind.RESOURCE,
            "تم إلغاء التبرع",
            f"ألغى المتبرع «{donation.title}».",
            {"resource_donation_id": donation.id},
        )
    return donation


def request_matches(resource_request):
    queryset = ResourceDonation.objects.filter(
        status=Status.AVAILABLE, category=resource_request.category
    ).exclude(donor=resource_request.requester)
    return filter_nearby(queryset, resource_request.location, resource_request.radius_km)


def close_request(resource_request, user, fulfilled):
    if resource_request.requester_id != user.id:
        raise PermissionDenied("فقط صاحب الطلب يمكنه تعديل حالته.")
    if resource_request.status != ResourceRequest.Status.OPEN:
        raise DomainError("هذا الطلب مغلق مسبقاً.")
    resource_request.status = (
        ResourceRequest.Status.FULFILLED if fulfilled else ResourceRequest.Status.CANCELLED
    )
    resource_request.save(update_fields=["status", "updated_at"])
    return resource_request
