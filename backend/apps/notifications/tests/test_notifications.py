import pytest
from channels.testing import WebsocketCommunicator
from rest_framework_simplejwt.tokens import AccessToken

from apps.notifications.services import notify
from config.asgi import application

URL = "/api/notifications/"


@pytest.mark.django_db
def test_list_and_mark_read(client_for, individual, other_individual):
    notify(individual, "system", "أهلاً", "مرحبا بك")
    notify(individual, "system", "ثاني", "...")
    notify(other_individual, "system", "ليس لك", "...")
    client = client_for(individual)
    assert client.get(URL).data["count"] == 2
    assert client.get(f"{URL}unread-count/").data["count"] == 2
    first = client.get(URL).data["results"][0]["id"]
    client.post(f"{URL}{first}/read/")
    assert client.get(f"{URL}unread-count/").data["count"] == 1
    client.post(f"{URL}read-all/")
    assert client.get(f"{URL}unread-count/").data["count"] == 0


@pytest.mark.django_db(transaction=True)
async def test_websocket_requires_token():
    communicator = WebsocketCommunicator(application, "/ws/events/")
    connected, code = await communicator.connect()
    assert not connected
    await communicator.disconnect()


@pytest.mark.django_db(transaction=True)
async def test_websocket_receives_notifications(individual):
    from channels.db import database_sync_to_async

    token = str(AccessToken.for_user(individual))
    communicator = WebsocketCommunicator(application, f"/ws/events/?token={token}")
    connected, _ = await communicator.connect()
    assert connected

    await communicator.send_json_to({"type": "ping"})
    assert await communicator.receive_json_from() == {"type": "pong"}

    await database_sync_to_async(notify)(individual, "system", "تجربة", "رسالة فورية")
    event = await communicator.receive_json_from(timeout=3)
    assert event["type"] == "notification"
    assert event["payload"]["title"] == "تجربة"
    await communicator.disconnect()
