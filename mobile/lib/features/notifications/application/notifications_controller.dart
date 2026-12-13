import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/realtime/events_socket.dart';
import '../../medications/application/medication_providers.dart';
import '../../resources/application/resource_providers.dart';
import '../data/notification_repository.dart';

class NotificationsController extends AsyncNotifier<List<AppNotification>> {
  NotificationRepository get _repository => ref.read(notificationRepositoryProvider);

  @override
  Future<List<AppNotification>> build() async {
    ref.listen(serverEventsProvider, (_, next) {
      final event = next.valueOrNull;
      if (event == null || event.type != 'notification') return;
      receive(AppNotification.fromJson(event.payload));
    });
    return _repository.list();
  }

  /// A live notification also means some data changed on the server.
  void receive(AppNotification notification) {
    final current = state.valueOrNull ?? const [];
    if (current.any((n) => n.id == notification.id)) return;
    state = AsyncData([notification, ...current]);
    switch (notification.kind) {
      case 'medication':
        invalidateMedications(ref.invalidate);
      case 'resource' || 'wishlist':
        invalidateResources(ref.invalidate);
    }
  }

  Future<void> markRead(int id) async {
    final current = state.valueOrNull ?? const [];
    state = AsyncData([for (final n in current) n.id == id ? n.markedRead() : n]);
    await _repository.markRead(id);
  }

  Future<void> markAllRead() async {
    final current = state.valueOrNull ?? const [];
    state = AsyncData([for (final n in current) n.markedRead()]);
    await _repository.markAllRead();
  }
}

final notificationsControllerProvider =
    AsyncNotifierProvider<NotificationsController, List<AppNotification>>(NotificationsController.new);

final unreadNotificationsProvider = Provider<int>(
  (ref) => ref.watch(notificationsControllerProvider).valueOrNull?.where((n) => !n.isRead).length ?? 0,
);
