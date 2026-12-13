from datetime import timedelta

import pytest
from django.core.management import call_command
from django.utils import timezone

from apps.accounts.models import User
from apps.dashboard.models import AuditLog
from apps.medications.models import MedicationDonation, MedicationRequest
from apps.notifications.models import Notification
from apps.wishlist.models import WishlistItem

pytestmark = pytest.mark.django_db

DONATIONS = "/api/medications/donations/"
REQUESTS = "/api/medications/requests/"
DISTRIBUTIONS = "/api/medications/distributions/"


@pytest.fixture
def donation_payload(pharmacy, future_date):
    return {
        "pharmacy": pharmacy.id,
        "medication_name": "Paracetamol",
        "dosage": "500mg",
        "form": "tablet",
        "quantity": 10,
        "expiry_date": future_date.isoformat(),
    }


def _approved_donation(client_for, individual, pharmacy, payload, **overrides):
    response = client_for(individual).post(DONATIONS, {**payload, **overrides}, format="json")
    assert response.status_code == 201, response.data
    review = client_for(pharmacy).post(f"{DONATIONS}{response.data['id']}/review/", {"approve": True})
    assert review.status_code == 200, review.data
    return review.data


def _approved_request(client_for, requester, pharmacy, quantity=4, name="Paracetamol"):
    response = client_for(requester).post(
        REQUESTS,
        {"pharmacy": pharmacy.id, "medication_name": name, "quantity": quantity, "reason": "مرض مزمن"},
        format="json",
    )
    assert response.status_code == 201, response.data
    review = client_for(pharmacy).post(f"{REQUESTS}{response.data['id']}/review/", {"approve": True})
    assert review.status_code == 200, review.data
    return review.data


def test_full_workflow_donation_request_distribution(
    client_for, individual, other_individual, pharmacy, donation_payload
):
    donation = _approved_donation(client_for, individual, pharmacy, donation_payload)
    assert donation["status"] == "approved"
    assert donation["quantity_remaining"] == 10
    assert Notification.objects.filter(user=pharmacy, kind="medication").exists()

    med_request = _approved_request(client_for, other_individual, pharmacy, quantity=4)

    matches = client_for(pharmacy).get(f"{REQUESTS}{med_request['id']}/matches/")
    assert [m["id"] for m in matches.data] == [donation["id"]]

    response = client_for(pharmacy).post(
        DISTRIBUTIONS,
        {"donation": donation["id"], "request": med_request["id"], "quantity": 4},
        format="json",
    )
    assert response.status_code == 201, response.data

    stored_donation = MedicationDonation.objects.get(pk=donation["id"])
    stored_request = MedicationRequest.objects.get(pk=med_request["id"])
    assert stored_donation.quantity_remaining == 6
    assert stored_donation.status == "approved"
    assert stored_request.status == "fulfilled"
    assert Notification.objects.filter(user=other_individual, title="دواؤك جاهز للاستلام").exists()
    assert Notification.objects.filter(user=individual, title="تبرعك وصل لمحتاج").exists()
    assert AuditLog.objects.filter(action="distribute_medication", actor=pharmacy).exists()

    # Both sides can see the distribution; an unrelated user cannot.
    assert client_for(other_individual).get(DISTRIBUTIONS).data["count"] == 1
    assert client_for(individual).get(DISTRIBUTIONS).data["count"] == 1


def test_donation_fully_distributed_changes_status(
    client_for, individual, other_individual, pharmacy, donation_payload
):
    donation = _approved_donation(client_for, individual, pharmacy, donation_payload, quantity=3)
    med_request = _approved_request(client_for, other_individual, pharmacy, quantity=5)
    client_for(pharmacy).post(
        DISTRIBUTIONS,
        {"donation": donation["id"], "request": med_request["id"], "quantity": 3},
        format="json",
    )
    assert MedicationDonation.objects.get(pk=donation["id"]).status == "distributed"
    stored_request = MedicationRequest.objects.get(pk=med_request["id"])
    assert stored_request.status == "approved"
    assert stored_request.quantity_outstanding == 2


def test_cannot_distribute_more_than_available_or_needed(
    client_for, individual, other_individual, pharmacy, donation_payload
):
    donation = _approved_donation(client_for, individual, pharmacy, donation_payload, quantity=3)
    med_request = _approved_request(client_for, other_individual, pharmacy, quantity=2)
    client = client_for(pharmacy)
    too_much_stock = client.post(
        DISTRIBUTIONS,
        {"donation": donation["id"], "request": med_request["id"], "quantity": 5},
        format="json",
    )
    assert too_much_stock.status_code == 400
    too_much_need = client.post(
        DISTRIBUTIONS,
        {"donation": donation["id"], "request": med_request["id"], "quantity": 3},
        format="json",
    )
    assert too_much_need.status_code == 400
    assert MedicationDonation.objects.get(pk=donation["id"]).quantity_remaining == 3


def test_rejects_medicine_expiring_too_soon(client_for, individual, donation_payload):
    soon = timezone.localdate() + timedelta(days=5)
    response = client_for(individual).post(
        DONATIONS, {**donation_payload, "expiry_date": soon.isoformat()}, format="json"
    )
    assert response.status_code == 400


def test_cannot_donate_to_unverified_pharmacy(client_for, individual, make_user, donation_payload):
    unverified = make_user(role=User.Role.PHARMACY, verified=False)
    response = client_for(individual).post(
        DONATIONS, {**donation_payload, "pharmacy": unverified.id}, format="json"
    )
    assert response.status_code == 400
    assert "pharmacy" in response.data


def test_only_target_pharmacy_can_review(client_for, individual, make_user, donation_payload):
    created = client_for(individual).post(DONATIONS, donation_payload, format="json").data
    other_pharmacy = make_user(role=User.Role.PHARMACY)
    # The donation is invisible to other pharmacies.
    response = client_for(other_pharmacy).post(f"{DONATIONS}{created['id']}/review/", {"approve": True})
    assert response.status_code == 404
    # Individuals are not pharmacies at all.
    response = client_for(individual).post(f"{DONATIONS}{created['id']}/review/", {"approve": True})
    assert response.status_code == 403


def test_unverified_pharmacy_cannot_review(client_for, individual, make_user, donation_payload, pharmacy):
    created = client_for(individual).post(DONATIONS, donation_payload, format="json").data
    pharmacy.is_verified = False
    pharmacy.save()
    response = client_for(pharmacy).post(f"{DONATIONS}{created['id']}/review/", {"approve": True})
    assert response.status_code == 403


def test_reject_requires_reason_and_cannot_be_reviewed_twice(
    client_for, individual, pharmacy, donation_payload
):
    created = client_for(individual).post(DONATIONS, donation_payload, format="json").data
    url = f"{DONATIONS}{created['id']}/review/"
    client = client_for(pharmacy)
    assert client.post(url, {"approve": False}).status_code == 400
    assert client.post(url, {"approve": False, "note": "العلبة مفتوحة"}).status_code == 200
    assert client.post(url, {"approve": True}).status_code == 400


def test_donor_can_cancel_only_pending(client_for, individual, pharmacy, donation_payload):
    created = client_for(individual).post(DONATIONS, donation_payload, format="json").data
    assert client_for(individual).post(f"{DONATIONS}{created['id']}/cancel/").status_code == 200
    approved = _approved_donation(client_for, individual, pharmacy, donation_payload)
    assert client_for(individual).post(f"{DONATIONS}{approved['id']}/cancel/").status_code == 400


def test_requests_are_private(client_for, individual, other_individual, pharmacy):
    med_request = _approved_request(client_for, individual, pharmacy)
    assert client_for(other_individual).get(f"{REQUESTS}{med_request['id']}/").status_code == 404
    assert client_for(individual).get(f"{REQUESTS}{med_request['id']}/").status_code == 200


def test_matches_are_first_expiry_first_out(
    client_for, individual, pharmacy, other_individual, donation_payload
):
    later = _approved_donation(
        client_for,
        individual,
        pharmacy,
        donation_payload,
        expiry_date=(timezone.localdate() + timedelta(days=300)).isoformat(),
    )
    sooner = _approved_donation(
        client_for,
        individual,
        pharmacy,
        donation_payload,
        expiry_date=(timezone.localdate() + timedelta(days=60)).isoformat(),
    )
    _approved_donation(client_for, individual, pharmacy, donation_payload, medication_name="Insulin")
    med_request = _approved_request(client_for, other_individual, pharmacy, name="paracetamol")
    matches = client_for(pharmacy).get(f"{REQUESTS}{med_request['id']}/matches/").data
    assert [m["id"] for m in matches] == [sooner["id"], later["id"]]


def test_expire_command_marks_old_stock(individual, pharmacy):
    stale = MedicationDonation.objects.create(
        donor=individual,
        pharmacy=pharmacy,
        medication_name="Old",
        dosage="1",
        quantity=2,
        quantity_remaining=2,
        expiry_date=timezone.localdate() - timedelta(days=1),
        status="approved",
    )
    call_command("expire_medications")
    stale.refresh_from_db()
    assert stale.status == "expired"
    assert stale.quantity_remaining == 0


def test_approved_medicine_notifies_matching_wishlist(
    client_for, individual, other_individual, pharmacy, donation_payload
):
    WishlistItem.objects.create(user=other_individual, keyword="paracetamol", radius_km=10)
    WishlistItem.objects.create(user=other_individual, keyword="insulin", radius_km=10)
    _approved_donation(client_for, individual, pharmacy, donation_payload)
    assert Notification.objects.filter(user=other_individual, kind="wishlist").count() == 1


def test_pharmacy_stats(client_for, individual, pharmacy, donation_payload):
    _approved_donation(client_for, individual, pharmacy, donation_payload)
    client_for(individual).post(DONATIONS, donation_payload, format="json")
    stats = client_for(pharmacy).get("/api/medications/pharmacy-stats/").data
    assert stats["pending_donations"] == 1
    assert stats["stock_units"] == 10
