import pytest
from django.urls import reverse

from apps.accounts.models import User
from apps.notifications.models import Notification

pytestmark = pytest.mark.django_db

REGISTER = reverse("register")
LOGIN = reverse("login")


def test_individual_registers_verified_and_can_login(client_for):
    client = client_for()
    response = client.post(
        REGISTER,
        {"email": "Sara@Test.local", "password": "Str0ng-pass!", "first_name": "سارة", "role": "individual"},
        format="json",
    )
    assert response.status_code == 201, response.data
    assert response.data["is_verified"] is True
    assert response.data["email"] == "sara@test.local"

    login = client.post(LOGIN, {"email": "SARA@test.local", "password": "Str0ng-pass!"}, format="json")
    assert login.status_code == 200
    assert {"access", "refresh", "user"} <= set(login.data)
    assert login.data["user"]["role"] == "individual"


def test_pharmacy_registration_requires_license_and_waits_for_admin(client_for, admin_user):
    client = client_for()
    missing = client.post(
        REGISTER,
        {"email": "ph@test.local", "password": "Str0ng-pass!", "first_name": "x", "role": "pharmacy"},
        format="json",
    )
    assert missing.status_code == 400
    assert {"organization_name", "license_number", "location"} <= set(missing.data)

    response = client.post(
        REGISTER,
        {
            "email": "ph@test.local",
            "password": "Str0ng-pass!",
            "first_name": "أحمد",
            "role": "pharmacy",
            "organization_name": "صيدلية الشفاء",
            "license_number": "LIC-1",
            "location": {"lat": 33.5, "lng": 36.3},
        },
        format="json",
    )
    assert response.status_code == 201, response.data
    assert response.data["is_verified"] is False
    assert response.data["display_name"] == "صيدلية الشفاء"
    assert Notification.objects.filter(user=admin_user, kind="verification").exists()


def test_duplicate_email_and_weak_password_rejected(client_for, individual):
    response = client_for().post(
        REGISTER,
        {"email": individual.email, "password": "123", "first_name": "x", "role": "individual"},
        format="json",
    )
    assert response.status_code == 400
    assert "email" in response.data


def test_cannot_self_register_as_admin(client_for):
    response = client_for().post(
        REGISTER,
        {"email": "a@test.local", "password": "Str0ng-pass!", "first_name": "x", "role": "admin"},
        format="json",
    )
    assert response.status_code == 400


def test_suspended_user_cannot_login(client_for, make_user):
    user = make_user(is_active=False)
    response = client_for().post(LOGIN, {"email": user.email, "password": "Str0ng-pass!"}, format="json")
    assert response.status_code == 401


def test_me_update_location_and_password(client_for, individual):
    client = client_for(individual)
    response = client.patch(
        reverse("me"), {"phone": "0999", "location": {"lat": 33.1, "lng": 36.1}}, format="json"
    )
    assert response.status_code == 200
    assert response.data["location"] == {"lat": 33.1, "lng": 36.1}

    bad = client.patch(reverse("me"), {"location": {"lat": 200, "lng": 0}}, format="json")
    assert bad.status_code == 400

    wrong = client.post(reverse("change-password"), {"old_password": "nope", "new_password": "N3w-pass!!"})
    assert wrong.status_code == 400
    ok = client.post(
        reverse("change-password"), {"old_password": "Str0ng-pass!", "new_password": "N3w-pass!!x"}
    )
    assert ok.status_code == 204
    individual.refresh_from_db()
    assert individual.check_password("N3w-pass!!x")


def test_pharmacies_endpoint_lists_only_verified_and_sorts_by_distance(client_for, make_user, individual):
    from conftest import FAR_AWAY, NEARBY

    near = make_user(role=User.Role.PHARMACY, location=NEARBY)
    far = make_user(role=User.Role.PHARMACY, location=FAR_AWAY)
    make_user(role=User.Role.PHARMACY, verified=False)

    client = client_for(individual)
    everything = client.get(reverse("pharmacies"))
    assert {p["id"] for p in everything.data["results"]} == {near.id, far.id}

    nearby = client.get(reverse("pharmacies"), {"lat": 33.5138, "lng": 36.2765, "radius": 10})
    results = nearby.data["results"]
    assert [p["id"] for p in results] == [near.id]
    assert 0 < results[0]["distance_km"] < 5


def test_endpoints_require_authentication(client_for):
    assert client_for().get(reverse("me")).status_code == 401
