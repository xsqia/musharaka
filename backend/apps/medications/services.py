"""Pharmacy-verified medication workflow.

donation:  pending → approved → distributed      (or rejected / cancelled / expired)
request:   pending → approved → fulfilled        (or rejected / cancelled)
A pharmacy links an approved donation to an approved request by recording a
:class:`Distribution`; quantities and statuses are updated atomically.
"""

from datetime import timedelta

from django.conf import settings
from django.db import transaction
from django.db.models import Q
from django.utils import timezone
from rest_framework.exceptions import PermissionDenied

from apps.dashboard.services import log_action
from apps.notifications.models import Notification
from apps.notifications.services import notify
from apps.wishlist.services import match_medication_donation
from common.exceptions import DomainError

from .models import Distribution, MedicationDonation, MedicationRequest

DonationStatus = MedicationDonation.Status
RequestStatus = MedicationRequest.Status


def min_expiry_date():
    return timezone.localdate() + timedelta(days=settings.MUSHARAKA["MIN_EXPIRY_DAYS"])


def _check_pharmacy(pharmacy):
    if pharmacy.role != "pharmacy" or not pharmacy.is_verified or not pharmacy.is_active:
        raise DomainError("يجب اختيار صيدلية موثّقة.")


def _check_owner_pharmacy(user, obj):
    if obj.pharmacy_id != user.id:
        raise PermissionDenied("هذا العنصر غير مرسل إلى صيدليتك.")


# ---------------------------------------------------------------- donations
@transaction.atomic
def create_donation(donor, **data):
    _check_pharmacy(data["pharmacy"])
    if data["expiry_date"] < min_expiry_date():
        raise DomainError(
            f"لا نقبل أدوية تنتهي صلاحيتها قبل {settings.MUSHARAKA['MIN_EXPIRY_DAYS']} يوماً من اليوم."
        )
    donation = MedicationDonation.objects.create(donor=donor, **data)
    notify(
        donation.pharmacy,
        Notification.Kind.MEDICATION,
        "تبرع دواء جديد للمراجعة",
        f"{donor.display_name} يريد التبرع بـ«{donation}».",
        {"medication_donation_id": donation.id},
    )
    return donation


@transaction.atomic
def review_donation(pharmacy, donation, approve, note=""):
    donation = MedicationDonation.objects.select_for_update().get(pk=donation.pk)
    _check_owner_pharmacy(pharmacy, donation)
    if donation.status != DonationStatus.PENDING:
        raise DomainError("تمت مراجعة هذا التبرع مسبقاً.")
    if approve and donation.expiry_date < timezone.localdate():
        raise DomainError("لا يمكن قبول دواء منتهي الصلاحية.")
    if not approve and not note:
        raise DomainError("يرجى كتابة سبب الرفض.")
    donation.status = DonationStatus.APPROVED if approve else DonationStatus.REJECTED
    donation.quantity_remaining = donation.quantity if approve else 0
    donation.review_note = note
    donation.reviewed_at = timezone.now()
    donation.save()
    log_action(pharmacy, "approve_med_donation" if approve else "reject_med_donation", donation, note=note)
    notify(
        donation.donor,
        Notification.Kind.MEDICATION,
        "تم قبول تبرعك بالدواء" if approve else "لم يتم قبول تبرعك بالدواء",
        f"«{donation}» — {pharmacy.display_name}" + (f": {note}" if note else ""),
        {"medication_donation_id": donation.id},
    )
    if approve:
        match_medication_donation(donation)
    return donation


@transaction.atomic
def cancel_donation(user, donation):
    donation = MedicationDonation.objects.select_for_update().get(pk=donation.pk)
    if donation.donor_id != user.id:
        raise PermissionDenied("فقط المتبرع يمكنه إلغاء التبرع.")
    if donation.status != DonationStatus.PENDING:
        raise DomainError("لا يمكن إلغاء التبرع بعد مراجعته من الصيدلية.")
    donation.status = DonationStatus.CANCELLED
    donation.save(update_fields=["status", "updated_at"])
    return donation


def expire_donations(today=None):
    """Mark stale stock as expired. Run daily (cron / n8n): ``manage.py expire_medications``."""
    today = today or timezone.localdate()
    return MedicationDonation.objects.filter(
        status__in=[DonationStatus.PENDING, DonationStatus.APPROVED], expiry_date__lt=today
    ).update(status=DonationStatus.EXPIRED, quantity_remaining=0, updated_at=timezone.now())


# ----------------------------------------------------------------- requests
@transaction.atomic
def create_request(requester, **data):
    _check_pharmacy(data["pharmacy"])
    medication_request = MedicationRequest.objects.create(requester=requester, **data)
    notify(
        medication_request.pharmacy,
        Notification.Kind.MEDICATION,
        "طلب دواء جديد",
        f"{requester.display_name} يحتاج «{medication_request}».",
        {"medication_request_id": medication_request.id},
    )
    return medication_request


@transaction.atomic
def review_request(pharmacy, medication_request, approve, note=""):
    medication_request = MedicationRequest.objects.select_for_update().get(pk=medication_request.pk)
    _check_owner_pharmacy(pharmacy, medication_request)
    if medication_request.status != RequestStatus.PENDING:
        raise DomainError("تمت مراجعة هذا الطلب مسبقاً.")
    if not approve and not note:
        raise DomainError("يرجى كتابة سبب الرفض.")
    medication_request.status = RequestStatus.APPROVED if approve else RequestStatus.REJECTED
    medication_request.review_note = note
    medication_request.reviewed_at = timezone.now()
    medication_request.save()
    log_action(
        pharmacy, "approve_med_request" if approve else "reject_med_request", medication_request, note=note
    )
    notify(
        medication_request.requester,
        Notification.Kind.MEDICATION,
        "تم قبول طلبك للدواء" if approve else "لم يتم قبول طلبك للدواء",
        f"«{medication_request}» — {pharmacy.display_name}" + (f": {note}" if note else ""),
        {"medication_request_id": medication_request.id},
    )
    return medication_request


@transaction.atomic
def cancel_request(user, medication_request):
    medication_request = MedicationRequest.objects.select_for_update().get(pk=medication_request.pk)
    if medication_request.requester_id != user.id:
        raise PermissionDenied("فقط صاحب الطلب يمكنه إلغاؤه.")
    if medication_request.status not in (RequestStatus.PENDING, RequestStatus.APPROVED):
        raise DomainError("لا يمكن إلغاء هذا الطلب.")
    medication_request.status = RequestStatus.CANCELLED
    medication_request.save(update_fields=["status", "updated_at"])
    return medication_request


def request_matches(medication_request):
    """Approved stock at the same pharmacy, soonest expiry first (FEFO)."""
    name = medication_request.medication_name.strip()
    return (
        MedicationDonation.objects.filter(
            pharmacy_id=medication_request.pharmacy_id,
            status=DonationStatus.APPROVED,
            quantity_remaining__gt=0,
            expiry_date__gte=timezone.localdate(),
        )
        .filter(Q(medication_name__icontains=name) | Q(medication_name__in=name.split()))
        .order_by("expiry_date")
    )


# ------------------------------------------------------------ distributions
@transaction.atomic
def distribute(pharmacy, donation, medication_request, quantity, notes=""):
    donation = MedicationDonation.objects.select_for_update().get(pk=donation.pk)
    medication_request = MedicationRequest.objects.select_for_update().get(pk=medication_request.pk)
    _check_owner_pharmacy(pharmacy, donation)
    _check_owner_pharmacy(pharmacy, medication_request)

    if donation.status != DonationStatus.APPROVED:
        raise DomainError("التبرع غير متاح للتوزيع.")
    if donation.expiry_date < timezone.localdate():
        raise DomainError("لا يمكن توزيع دواء منتهي الصلاحية.")
    if medication_request.status != RequestStatus.APPROVED:
        raise DomainError("يجب قبول الطلب قبل التوزيع.")
    if quantity < 1:
        raise DomainError("الكمية يجب أن تكون 1 على الأقل.")
    if quantity > donation.quantity_remaining:
        raise DomainError(f"الكمية المتوفرة من التبرع {donation.quantity_remaining} فقط.")
    if quantity > medication_request.quantity_outstanding:
        raise DomainError(f"الطلب يحتاج {medication_request.quantity_outstanding} فقط.")

    distribution = Distribution.objects.create(
        pharmacy=pharmacy,
        donation=donation,
        request=medication_request,
        quantity=quantity,
        notes=notes,
    )
    donation.quantity_remaining -= quantity
    if donation.quantity_remaining == 0:
        donation.status = DonationStatus.DISTRIBUTED
    donation.save(update_fields=["quantity_remaining", "status", "updated_at"])

    medication_request.quantity_fulfilled += quantity
    if medication_request.quantity_outstanding == 0:
        medication_request.status = RequestStatus.FULFILLED
    medication_request.save(update_fields=["quantity_fulfilled", "status", "updated_at"])

    log_action(pharmacy, "distribute_medication", distribution, quantity=quantity)
    notify(
        medication_request.requester,
        Notification.Kind.MEDICATION,
        "دواؤك جاهز للاستلام",
        f"خصصت {pharmacy.display_name} لك {quantity} من «{donation.medication_name}».",
        {"medication_request_id": medication_request.id, "distribution_id": distribution.id},
    )
    notify(
        donation.donor,
        Notification.Kind.MEDICATION,
        "تبرعك وصل لمحتاج",
        f"تم توزيع {quantity} من «{donation.medication_name}» الذي تبرعت به. شكراً لك!",
        {"medication_donation_id": donation.id},
    )
    return distribution
