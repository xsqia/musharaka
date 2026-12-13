import pytest

pytestmark = pytest.mark.django_db

URL = "/api/wishlist/"


def test_crud_and_validation(client_for, individual, other_individual, category):
    client = client_for(individual)
    assert client.post(URL, {"radius_km": 5}, format="json").status_code == 400
    created = client.post(URL, {"category": category.id, "keyword": "حذاء"}, format="json")
    assert created.status_code == 201
    assert created.data["category_name"] == category.name
    assert client.get(URL).data["count"] == 1
    assert client_for(other_individual).get(URL).data["count"] == 0
    assert client_for(other_individual).delete(f"{URL}{created.data['id']}/").status_code == 404
    assert client.delete(f"{URL}{created.data['id']}/").status_code == 204
