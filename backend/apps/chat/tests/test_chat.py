import pytest

pytestmark = pytest.mark.django_db

URL = "/api/chat/conversations/"


def test_start_conversation_is_idempotent_and_messages_flow(client_for, individual, other_individual):
    alice, bob = client_for(individual), client_for(other_individual)
    first = alice.post(URL, {"participant": other_individual.id, "message": "مرحبا"}, format="json")
    assert first.status_code == 201
    again = alice.post(URL, {"participant": other_individual.id}, format="json")
    assert again.status_code == 200
    assert again.data["id"] == first.data["id"]

    conv_id = first.data["id"]
    listing = bob.get(URL).data["results"]
    assert listing[0]["unread_count"] == 1
    assert listing[0]["last_message"]["body"] == "مرحبا"

    reply = bob.post(f"{URL}{conv_id}/messages/", {"body": "أهلاً"}, format="json")
    assert reply.status_code == 201
    assert bob.post(f"{URL}{conv_id}/read/").data["updated"] == 1
    messages = alice.get(f"{URL}{conv_id}/messages/").data["results"]
    assert [m["body"] for m in messages] == ["أهلاً", "مرحبا"]


def test_outsider_cannot_read_conversation(client_for, individual, other_individual, make_user):
    conv = client_for(individual).post(URL, {"participant": other_individual.id}, format="json").data
    outsider = client_for(make_user())
    assert outsider.get(f"{URL}{conv['id']}/messages/").status_code == 404


def test_empty_message_and_self_chat_rejected(client_for, individual, other_individual):
    client = client_for(individual)
    assert client.post(URL, {"participant": individual.id}, format="json").status_code == 400
    conv = client.post(URL, {"participant": other_individual.id}, format="json").data
    assert client.post(f"{URL}{conv['id']}/messages/", {"body": "   "}, format="json").status_code == 400
