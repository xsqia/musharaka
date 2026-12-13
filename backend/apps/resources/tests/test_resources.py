import pytest

from apps.chat.models import Conversation
from apps.notifications.models import Notification
from apps.resources.models import Category, ResourceDonation
from apps.wishlist.models import WishlistItem
from conftest import FAR_AWAY

pytestmark = pytest.mark.django_db

DONATIONS = "/api/resource-donations/"
REQUESTS = "/api/resource-requests/"
NEAR = {"lat": 33.5150, "lng": 36.2780}


def _donate(client, category, **extra):
    payload = {"category": category.id, "title": "جاكيت شتوي", "quantity": 2, "location": NEAR, **extra}
    response = client.post(DONATIONS, payload, format="json")
    assert response.status_code == 201, response.data
    return response.data


def test_create_and_browse_nearby(client_for, individual, other_individual, category):
    donation = _donate(client_for(individual), category)
    assert donation["status"] == "available"
    assert donation["location"] == NEAR

    client = client_for(other_individual)
    near = client.get(DONATIONS, {"lat": 33.5138, "lng": 36.2765, "radius": 5}).data["results"]
    assert [d["id"] for d in near] == [donation["id"]]
    assert near[0]["distance_km"] is not None

    far = client.get(DONATIONS, {"lat": FAR_AWAY.y, "lng": FAR_AWAY.x, "radius": 5}).data["results"]
    assert far == []


def test_reservation_lifecycle_creates_conversation(client_for, individual, other_individual, category):
    donation = _donate(client_for(individual), category)
    url = f"{DONATIONS}{donation['id']}/"

    assert client_for(individual).post(f"{url}reserve/").status_code == 400  # own donation

    reserved = client_for(other_individual).post(f"{url}reserve/")
    assert reserved.status_code == 200
    assert reserved.data["status"] == "reserved"
    assert Conversation.objects.filter(participants=individual).filter(participants=other_individual).exists()
    assert Notification.objects.filter(user=individual, title="تم حجز تبرعك").exists()

    # Reserved items are hidden from third parties.
    assert client_for(other_individual).post(f"{url}reserve/").status_code == 400

    assert client_for(other_individual).post(f"{url}complete/").status_code == 403
    done = client_for(individual).post(f"{url}complete/")
    assert done.data["status"] == "completed"


def test_release_returns_item_to_available(client_for, individual, other_individual, category):
    donation = _donate(client_for(individual), category)
    url = f"{DONATIONS}{donation['id']}/"
    client_for(other_individual).post(f"{url}reserve/")
    released = client_for(other_individual).post(f"{url}release/")
    assert released.data["status"] == "available"
    assert released.data["reserved_by"] is None


def test_category_requiring_review_needs_admin(client_for, individual, admin_user, other_individual):
    category = Category.objects.create(name="أجهزة طبية", requires_review=True)
    donation = _donate(client_for(individual), category)
    assert donation["status"] == "pending_review"
    # Not visible to others while pending.
    assert client_for(other_individual).get(f"{DONATIONS}{donation['id']}/").status_code == 404
    assert (
        client_for(individual).post(f"{DONATIONS}{donation['id']}/review/", {"approve": True}).status_code
        == 403
    )
    approved = client_for(admin_user).post(f"{DONATIONS}{donation['id']}/review/", {"approve": True})
    assert approved.data["status"] == "available"


def test_wishlist_and_open_requests_are_notified(
    client_for, individual, other_individual, category, make_user
):
    WishlistItem.objects.create(user=other_individual, category=category, keyword="جاكيت", radius_km=10)
    far_user = make_user(location=FAR_AWAY)
    WishlistItem.objects.create(user=far_user, category=category, radius_km=10)
    requester = make_user()
    client_for(requester).post(
        REQUESTS,
        {"category": category.id, "title": "أحتاج ملابس شتوية", "location": NEAR, "radius_km": 5},
        format="json",
    )

    _donate(client_for(individual), category)

    assert Notification.objects.filter(user=other_individual, kind="wishlist").count() == 1
    assert not Notification.objects.filter(user=far_user).exists()
    assert Notification.objects.filter(user=requester, title="تبرع جديد يطابق طلبك").exists()


def test_request_matches_and_close(client_for, individual, other_individual, category):
    donation = _donate(client_for(individual), category)
    created = (
        client_for(other_individual)
        .post(
            REQUESTS,
            {"category": category.id, "title": "ملابس", "location": NEAR, "radius_km": 3},
            format="json",
        )
        .data
    )
    matches = client_for(other_individual).get(f"{REQUESTS}{created['id']}/matches/").data["results"]
    assert [m["id"] for m in matches] == [donation["id"]]

    assert client_for(individual).post(f"{REQUESTS}{created['id']}/fulfill/").status_code == 403
    done = client_for(other_individual).post(f"{REQUESTS}{created['id']}/fulfill/")
    assert done.data["status"] == "fulfilled"


def test_pharmacy_cannot_create_resource_donation(client_for, pharmacy, category):
    response = client_for(pharmacy).post(
        DONATIONS, {"category": category.id, "title": "x", "location": NEAR}, format="json"
    )
    assert response.status_code == 403


def test_only_owner_can_edit(client_for, individual, other_individual, category):
    donation = _donate(client_for(individual), category)
    url = f"{DONATIONS}{donation['id']}/"
    client_for(other_individual).post(f"{url}reserve/")
    assert client_for(individual).patch(url, {"title": "تعديل"}, format="json").status_code == 400
    assert ResourceDonation.objects.get(pk=donation["id"]).title == "جاكيت شتوي"


def test_categories_admin_only_write(client_for, individual, admin_user):
    assert client_for(individual).post("/api/categories/", {"name": "طعام"}).status_code == 403
    assert client_for(admin_user).post("/api/categories/", {"name": "طعام"}, format="json").status_code == 201
    assert len(client_for(individual).get("/api/categories/").data) == 1
