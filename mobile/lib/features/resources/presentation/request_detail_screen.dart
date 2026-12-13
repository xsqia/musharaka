import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/utils/formatters.dart';
import '../../../core/widgets/async_value_view.dart';
import '../../../core/widgets/feedback.dart';
import '../../../core/widgets/status_chip.dart';
import '../../auth/application/auth_controller.dart';
import '../../chat/application/start_chat.dart';
import '../application/resource_providers.dart';
import '../data/resource_repository.dart';
import 'resource_cards.dart';

class RequestDetailScreen extends ConsumerWidget {
  const RequestDetailScreen({super.key, required this.id});

  final int id;

  Future<void> _act(BuildContext context, WidgetRef ref, String action, String confirmText, String done) async {
    if (!await confirm(context, confirmText)) return;
    try {
      await ref.read(resourceRepositoryProvider).requestAction(id, action);
      invalidateResources(ref.invalidate);
      if (context.mounted) showMessage(context, done);
    } catch (error) {
      if (context.mounted) showMessage(context, error.toString(), error: true);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final request = ref.watch(requestDetailProvider(id));
    final me = ref.watch(currentUserProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('تفاصيل الطلب')),
      body: AsyncValueView(
        value: request,
        onRetry: () => ref.invalidate(requestDetailProvider(id)),
        data: (r) {
          final isOwner = me?.id == r.requester.id;
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(r.title,
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold)),
                  ),
                  StatusChip(status: r.status, label: r.statusDisplay),
                ],
              ),
              const SizedBox(height: 8),
              Wrap(spacing: 8, children: [
                Chip(label: Text(r.categoryName)),
                Chip(label: Text('الأولوية: ${r.urgency.label}')),
                Chip(label: Text('الكمية: ${r.quantity}')),
                Chip(label: Text('النطاق: ${r.radiusKm} كم')),
              ]),
              if (r.description.isNotEmpty) ...[const SizedBox(height: 8), Text(r.description)],
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const CircleAvatar(child: Icon(Icons.person)),
                title: Text(r.requester.displayName),
                subtitle: Text('${timeAgo(r.createdAt)}'
                    '${r.distanceKm != null ? ' • يبعد ${formatDistance(r.distanceKm)}' : ''}'),
              ),
              if (!isOwner)
                OutlinedButton.icon(
                  onPressed: () => openChatWith(context, ref, r.requester.id, subject: r.title),
                  icon: const Icon(Icons.chat_outlined),
                  label: const Text('عندي ما يساعد، راسل صاحب الطلب'),
                ),
              if (isOwner && r.isOpen) ...[
                const SectionTitle('تبرعات متاحة تطابق طلبك'),
                _Matches(requestId: id),
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: () => _act(context, ref, 'fulfill', 'هل حصلت على ما تحتاجه؟', 'تم إغلاق الطلب كمُلبّى.'),
                  icon: const Icon(Icons.task_alt),
                  label: const Text('تم تلبية الطلب'),
                ),
                TextButton(
                  style: TextButton.styleFrom(foregroundColor: Colors.red),
                  onPressed: () => _act(context, ref, 'cancel', 'إلغاء الطلب؟', 'تم إلغاء الطلب.'),
                  child: const Text('إلغاء الطلب'),
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}

class _Matches extends ConsumerWidget {
  const _Matches({required this.requestId});

  final int requestId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final matches = ref.watch(requestMatchesProvider(requestId));
    return AsyncValueView(
      value: matches,
      data: (items) => items.isEmpty
          ? const Padding(
              padding: EdgeInsets.all(16),
              child: Text('لا يوجد تبرع مطابق حالياً، سنرسل لك إشعاراً فور توفره.', textAlign: TextAlign.center),
            )
          : Column(
              children: [
                for (final d in items) Padding(padding: const EdgeInsets.only(bottom: 8), child: DonationCard(donation: d)),
              ],
            ),
    );
  }
}
