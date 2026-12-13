import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

import '../../features/auth/application/auth_controller.dart';
import '../config/env.dart';
import '../storage/token_storage.dart';

/// An event pushed by the server: `notification` or `chat.message`.
class ServerEvent {
  const ServerEvent(this.type, this.payload);

  final String type;
  final Map<String, dynamic> payload;
}

/// Keeps one WebSocket open while signed in and reconnects with back-off.
class EventsSocket {
  EventsSocket(this._tokenReader);

  final Future<String?> Function() _tokenReader;
  final _controller = StreamController<ServerEvent>.broadcast();
  WebSocketChannel? _channel;
  StreamSubscription<dynamic>? _subscription;
  Timer? _reconnect;
  Timer? _ping;
  int _attempt = 0;
  bool _closed = false;

  Stream<ServerEvent> get events => _controller.stream;

  Future<void> connect() async {
    if (_closed) return;
    final token = await _tokenReader();
    if (token == null) return;
    try {
      final channel = WebSocketChannel.connect(Uri.parse('${Env.wsBaseUrl}/ws/events/?token=$token'));
      await channel.ready;
      _channel = channel;
      _attempt = 0;
      _subscription = channel.stream.listen(_onData, onDone: _scheduleReconnect, onError: (_) => _scheduleReconnect());
      _ping = Timer.periodic(const Duration(seconds: 25), (_) => _send({'type': 'ping'}));
    } catch (_) {
      _scheduleReconnect();
    }
  }

  void _onData(dynamic raw) {
    try {
      final data = jsonDecode(raw as String) as Map<String, dynamic>;
      final payload = data['payload'];
      if (payload is Map<String, dynamic>) _controller.add(ServerEvent(data['type'] as String, payload));
    } catch (_) {
      // Ignore malformed frames.
    }
  }

  void _send(Map<String, dynamic> message) => _channel?.sink.add(jsonEncode(message));

  void _scheduleReconnect() {
    _ping?.cancel();
    _subscription?.cancel();
    if (_closed) return;
    final delay = Duration(seconds: [2, 4, 8, 16, 30][_attempt.clamp(0, 4)]);
    _attempt++;
    _reconnect?.cancel();
    _reconnect = Timer(delay, connect);
  }

  Future<void> dispose() async {
    _closed = true;
    _reconnect?.cancel();
    _ping?.cancel();
    await _subscription?.cancel();
    await _channel?.sink.close();
    await _controller.close();
  }
}

/// Connected only while a user is signed in; recreated when the user changes.
final eventsSocketProvider = Provider<EventsSocket?>((ref) {
  final userId = ref.watch(currentUserProvider.select((user) => user?.id));
  if (userId == null) return null;
  final storage = ref.watch(tokenStorageProvider);
  final socket = EventsSocket(storage.readAccess)..connect();
  ref.onDispose(socket.dispose);
  return socket;
});

final serverEventsProvider = StreamProvider<ServerEvent>((ref) {
  final socket = ref.watch(eventsSocketProvider);
  return socket?.events ?? const Stream.empty();
});
