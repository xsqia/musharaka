import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/async_value_view.dart';
import '../application/notifications_controller.dart';
import '../data/notification_repository.dart';

/// Where a notification should take the user, based on its payload.
String? notificationRoute(AppNotification n) {
  final data = n.data;
  return switch (data) {
    {'conversation_id': final int id} => '/chats/$id',
    {'medication_request_id': final int id} => '/medications/requests/$id',
    {'medication_donation_id': final int id} => '/medications/donations/$id',
    {'resource_donation_id': final int id} => '/resources/donations/$id',
    {'resource_request_id': final int id} => '/resources/requests/$id',
    {'user_id': int _} => '/admin/verifications',
    _ => null,
  };
}

IconData notificationIcon(String kind) => switch (kind) {
      'verification' => Icons.verified_user_outlined,
      'medication' => Icons.medication_outlined,
      'resource' => Icons.inventory_2_outlined,
      'wishlist' => Icons.favorite_border,
      'chat' => Icons.chat_bubble_outline,
      _ => Icons.notifications_none,
    };

class NotificationsScreen extends ConsumerWidget {
  const NotificationsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notifications = ref.watch(notificationsControllerProvider);
    final unread = ref.watch(unreadNotificationsProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text('الإشعارات'),
        actions: [
          if (unread > 0)
            TextButton(
              onPressed: () => ref.read(notificationsControllerProvider.notifier).markAllRead(),
              child: const Text('قراءة الكل', style: TextStyle(color: Colors.white)),
            ),
        ],
      ),
      body: AsyncValueView(
        value: notifications,
        onRetry: () => ref.invalidate(notificationsControllerProvider),
        data: (items) => items.isEmpty
            ? const EmptyState(icon: Icons.notifications_off_outlined, message: 'لا توجد إشعارات بعد.')
            : RefreshIndicator(
                onRefresh: () => ref.refresh(notificationsControllerProvider.future),
                child: ListView.separated(
                  itemCount: items.length,
                  separatorBuilder: (_, _) => const Divider(height: 1),
                  itemBuilder: (context, i) {
                    final n = items[i];
                    return ListTile(
                      tileColor: n.isRead ? null : AppColors.primary.withValues(alpha: 0.06),
                      leading: CircleAvatar(child: Icon(notificationIcon(n.kind))),
                      title: Text(n.title, style: TextStyle(fontWeight: n.isRead ? FontWeight.normal : FontWeight.bold)),
                      subtitle: Text('${n.body}\n${timeAgo(n.createdAt)}'),
                      isThreeLine: true,
                      onTap: () {
                        if (!n.isRead) ref.read(notificationsControllerProvider.notifier).markRead(n.id);
                        final route = notificationRoute(n);
                        if (route != null) context.push(route);
                      },
                    );
                  },
                ),
              ),
      ),
    );
  }
}
