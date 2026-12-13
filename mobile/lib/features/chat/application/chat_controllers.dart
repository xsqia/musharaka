import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/realtime/events_socket.dart';
import '../data/chat_repository.dart';

class ConversationsController extends AsyncNotifier<List<Conversation>> {
  @override
  Future<List<Conversation>> build() {
    ref.listen(serverEventsProvider, (_, next) {
      if (next.valueOrNull?.type == 'chat.message') ref.invalidateSelf();
    });
    return ref.read(chatRepositoryProvider).conversations();
  }
}

final conversationsProvider =
    AsyncNotifierProvider<ConversationsController, List<Conversation>>(ConversationsController.new);

final unreadChatsProvider = Provider<int>(
  (ref) => ref.watch(conversationsProvider).valueOrNull?.fold<int>(0, (sum, c) => sum + c.unreadCount) ?? 0,
);

final conversationProvider = FutureProvider.autoDispose.family<Conversation, int>(
  (ref, id) => ref.watch(chatRepositoryProvider).conversation(id),
);

/// Messages of one conversation (newest first), live-updated from the socket.
class ChatMessagesController extends AutoDisposeFamilyAsyncNotifier<List<ChatMessage>, int> {
  ChatRepository get _repository => ref.read(chatRepositoryProvider);

  @override
  Future<List<ChatMessage>> build(int conversationId) async {
    ref.listen(serverEventsProvider, (_, next) {
      final event = next.valueOrNull;
      if (event?.type != 'chat.message') return;
      final message = ChatMessage.fromJson(event!.payload);
      if (message.conversationId != conversationId) return;
      _add(message);
      _repository.markRead(conversationId);
    });
    final messages = await _repository.messages(conversationId);
    await _repository.markRead(conversationId);
    ref.invalidate(conversationsProvider);
    return messages;
  }

  void _add(ChatMessage message) {
    final current = state.valueOrNull ?? const [];
    if (current.any((m) => m.id == message.id)) return;
    state = AsyncData([message, ...current]);
  }

  Future<void> send({String body = '', XFile? image}) async {
    final message = await _repository.send(arg, body: body, image: image);
    _add(message);
    ref.invalidate(conversationsProvider);
  }
}

final chatMessagesProvider =
    AsyncNotifierProvider.autoDispose.family<ChatMessagesController, List<ChatMessage>, int>(
  ChatMessagesController.new,
);
