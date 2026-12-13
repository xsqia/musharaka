import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/utils/formatters.dart';
import '../../../core/widgets/async_value_view.dart';
import '../../auth/application/auth_controller.dart';
import '../application/chat_controllers.dart';

class ConversationsScreen extends ConsumerWidget {
  const ConversationsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(currentUserProvider)!;
    final conversations = ref.watch(conversationsProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('المحادثات')),
      body: AsyncValueView(
        value: conversations,
        onRetry: () => ref.invalidate(conversationsProvider),
        data: (items) => items.isEmpty
            ? const EmptyState(
                icon: Icons.chat_bubble_outline,
                message: 'لا توجد محادثات.\nتبدأ المحادثة تلقائياً عند حجز تبرع أو التواصل مع صاحب طلب.',
              )
            : RefreshIndicator(
                onRefresh: () => ref.refresh(conversationsProvider.future),
                child: ListView.separated(
                  itemCount: items.length,
                  separatorBuilder: (_, _) => const Divider(height: 1),
                  itemBuilder: (context, i) {
                    final c = items[i];
                    final other = c.otherParticipant(me.id);
                    return ListTile(
                      onTap: () => context.push('/chats/${c.id}'),
                      leading: CircleAvatar(child: Text(other.displayName.characters.firstOrNull ?? '?')),
                      title: Text(other.displayName, style: const TextStyle(fontWeight: FontWeight.bold)),
                      subtitle: Text(
                        c.lastMessage?.body.isNotEmpty == true ? c.lastMessage!.body : (c.subject.isEmpty ? '—' : c.subject),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      trailing: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(timeAgo(c.lastMessage?.createdAt ?? c.updatedAt), style: const TextStyle(fontSize: 11)),
                          if (c.unreadCount > 0) ...[
                            const SizedBox(height: 4),
                            Badge(label: Text('${c.unreadCount}')),
                          ],
                        ],
                      ),
                    );
                  },
                ),
              ),
      ),
    );
  }
}
