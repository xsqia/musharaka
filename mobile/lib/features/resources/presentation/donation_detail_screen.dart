import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/utils/formatters.dart';
import '../../../core/widgets/app_image.dart';
import '../../../core/widgets/async_value_view.dart';
import '../../../core/widgets/feedback.dart';
import '../../../core/widgets/map_widgets.dart';
import '../../../core/widgets/status_chip.dart';
import '../../auth/application/auth_controller.dart';
import '../../chat/application/start_chat.dart';
import '../application/resource_providers.dart';
import '../data/resource_models.dart';
import '../data/resource_repository.dart';

class DonationDetailScreen extends ConsumerWidget {
  const DonationDetailScreen({super.key, required this.id});

  final int id;

  Future<void> _act(BuildContext context, WidgetRef ref, String action, String done, {String? confirmText}) async {
    if (confirmText != null && !await confirm(context, confirmText)) return;
    try {
      await ref.read(resourceRepositoryProvider).donationAction(id, action);
      invalidateResources(ref.invalidate);
      if (context.mounted) showMessage(context, done);
    } catch (error) {
      if (context.mounted) showMessage(context, error.toString(), error: true);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final donation = ref.watch(donationDetailProvider(id));
    final me = ref.watch(currentUserProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('تفاصيل التبرع')),
      body: AsyncValueView(
        value: donation,
        onRetry: () => ref.invalidate(donationDetailProvider(id)),
        data: (d) {
          final isOwner = me?.id == d.donor.id;
          final isReserver = me?.id == d.reservedBy?.id;
          return ListView(
            children: [
              AppImage(url: d.image, height: 220, width: double.infinity, icon: Icons.inventory_2_outlined),
              Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(d.title,
                              style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold)),
                        ),
                        StatusChip(status: d.status, label: d.statusDisplay),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      children: [
                        Chip(label: Text(d.categoryName)),
                        Chip(label: Text('الحالة: ${d.condition.label}')),
                        Chip(label: Text('الكمية: ${d.quantity}')),
                      ],
                    ),
                    if (d.description.isNotEmpty) ...[const SizedBox(height: 8), Text(d.description)],
                    const Divider(height: 32),
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const CircleAvatar(child: Icon(Icons.person)),
                      title: Text(d.donor.displayName),
                      subtitle: Text('نُشر ${timeAgo(d.createdAt)}'),
                    ),
                    if (d.address.isNotEmpty)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.place_outlined),
                        title: Text(d.address),
                        subtitle: d.distanceKm == null ? null : Text('يبعد ${formatDistance(d.distanceKm)}'),
                      ),
                    if (d.status == 'rejected' && d.reviewNote.isNotEmpty)
                      Text('سبب الرفض: ${d.reviewNote}', style: const TextStyle(color: Colors.red)),
                    if (d.reservedBy != null && (isOwner || isReserver))
                      Text('محجوز لـ: ${d.reservedBy!.displayName}'),
                    const SizedBox(height: 12),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: SizedBox(
                        height: 180,
                        child: FlutterMap(
                          options: MapOptions(
                            initialCenter: d.location,
                            initialZoom: 15,
                            interactionOptions: const InteractionOptions(flags: InteractiveFlag.none),
                          ),
                          children: [osmTiles(), MarkerLayer(markers: [pinMarker(d.location)])],
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
                    ..._actions(context, ref, d, isOwner: isOwner, isReserver: isReserver),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  List<Widget> _actions(BuildContext context, WidgetRef ref, ResourceDonation d,
      {required bool isOwner, required bool isReserver}) {
    final me = ref.read(currentUserProvider);
    final buttons = <Widget>[];
    if (!isOwner && d.isAvailable && (me?.canDonate ?? false)) {
      buttons.add(FilledButton.icon(
        onPressed: () => _act(context, ref, 'reserve', 'تم حجز التبرع، تواصل مع المتبرع لترتيب الاستلام.'),
        icon: const Icon(Icons.bookmark_add),
        label: const Text('احجز هذا التبرع'),
      ));
    }
    if (isOwner || isReserver) {
      if (d.isReserved || !isOwner) {
        final other = isOwner ? d.reservedBy : d.donor;
        if (other != null) {
          buttons.add(OutlinedButton.icon(
            onPressed: () => openChatWith(context, ref, other.id, subject: d.title),
            icon: const Icon(Icons.chat_outlined),
            label: Text('مراسلة ${other.displayName}'),
          ));
        }
      }
      if (d.isReserved) {
        buttons.add(FilledButton.icon(
          onPressed: () => _act(context, ref, 'complete', 'تم تأكيد التسليم. شكراً لمشاركتك!',
              confirmText: 'هل تم تسليم التبرع فعلاً؟'),
          icon: const Icon(Icons.task_alt),
          label: const Text('تأكيد التسليم'),
        ));
        buttons.add(TextButton(
          onPressed: () => _act(context, ref, 'release', 'تم إلغاء الحجز وعاد التبرع متاحاً.',
              confirmText: 'إلغاء الحجز؟'),
          child: const Text('إلغاء الحجز'),
        ));
      }
    }
    if (isOwner && (d.isAvailable || d.status == 'pending_review')) {
      buttons.add(TextButton(
        style: TextButton.styleFrom(foregroundColor: Colors.red),
        onPressed: () => _act(context, ref, 'cancel', 'تم إلغاء التبرع.', confirmText: 'هل تريد إلغاء هذا التبرع؟'),
        child: const Text('إلغاء التبرع'),
      ));
    }
    if (isOwner && d.isAvailable) {
      buttons.insert(
        0,
        Container(
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(color: Colors.green.shade50, borderRadius: BorderRadius.circular(10)),
          child: const Text('تبرعك ظاهر للمحتاجين القريبين، وسنعلمك عند حجزه.'),
        ),
      );
    }
    return [for (final b in buttons) Padding(padding: const EdgeInsets.only(bottom: 8), child: b)];
  }
}
