from channels.generic.websocket import AsyncJsonWebsocketConsumer

from .realtime import user_group


class UserEventsConsumer(AsyncJsonWebsocketConsumer):
    """One socket per signed-in user that carries notifications and chat messages."""

    async def connect(self):
        user = self.scope.get("user")
        if user is None or not user.is_authenticated:
            await self.close(code=4401)
            return
        self.group_name = user_group(user.id)
        await self.channel_layer.group_add(self.group_name, self.channel_name)
        await self.accept()

    async def disconnect(self, code):
        if hasattr(self, "group_name"):
            await self.channel_layer.group_discard(self.group_name, self.channel_name)

    async def receive_json(self, content, **kwargs):
        if content.get("type") == "ping":
            await self.send_json({"type": "pong"})

    async def push_event(self, event):
        await self.send_json({"type": event["event"], "payload": event["payload"]})
