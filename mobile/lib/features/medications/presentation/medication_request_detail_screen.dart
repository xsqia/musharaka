import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/widgets/app_image.dart';
import '../../../core/widgets/async_value_view.dart';
import '../../../core/widgets/feedback.dart';
import '../../../core/widgets/status_chip.dart';
import '../../auth/application/auth_controller.dart';
import '../../chat/application/start_chat.dart';
import '../application/medication_providers.dart';
import '../data/medication_models.dart';
import '../data/medication_repository.dart';
import 'medication_cards.dart';
import 'review_actions.dart';

class MedicationRequestDetailScreen extends ConsumerWidget {
  const MedicationRequestDetailScreen({super.key, required this.id});

  final int id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(currentUserProvider);
    final request = ref.watch(medicationRequestProvider(id));
    return Scaffold(
      appBar: AppBar(title: const Text('طلب دواء')),
      body: AsyncValueView(
        value: request,
        onRetry: () => ref.invalidate(medicationRequestProvider(id)),
        data: (r) {
          final isPharmacy = me?.id == r.pharmacy.id;
          final isRequester = me?.id == r.requester.id;
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Row(children: [
                Expanded(
                  child: Text('${r.medicationName} ${r.dosage}',
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold)),
                ),
                StatusChip(status: r.status, label: r.statusDisplay),
              ]),
              const SizedBox(height: 8),
              LinearProgressIndicator(value: r.quantity == 0 ? 0 : r.quantityFulfilled / r.quantity),
              const SizedBox(height: 4),
              Text('تم صرف ${r.quantityFulfilled} من ${r.quantity}'),
              const SizedBox(height: 12),
              Text('مقدّم الطلب: ${r.requester.displayName}'),
              Text('الصيدلية: ${r.pharmacy.name}'),
              Text('الأولوية: ${r.urgency.label}'),
              const SizedBox(height: 8),
              Text(r.reason),
              if (r.reviewNote.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text('ملاحظة الصيدلية: ${r.reviewNote}', style: const TextStyle(color: Colors.black54)),
              ],
              if (r.prescription != null && (isPharmacy || isRequester)) ...[
                const SizedBox(height: 12),
                const Text('الوصفة الطبية:'),
                const SizedBox(height: 6),
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: AppImage(url: r.prescription, height: 200, width: double.infinity),
                ),
              ],
              const SizedBox(height: 16),
              if (isPharmacy) ...[
                OutlinedButton.icon(
                  onPressed: () => openChatWith(context, ref, r.requester.id, subject: r.medicationName),
                  icon: const Icon(Icons.chat_outlined),
                  label: const Text('مراسلة مقدّم الطلب'),
                ),
                const SizedBox(height: 8),
              ],
              if (isPharmacy && r.isPending)
                ReviewButtons(
                  onReview: (approve, note) =>
                      ref.read(medicationRepositoryProvider).reviewRequest(id, approve: approve, note: note),
                ),
              if (isPharmacy && r.isApproved) ...[
                const SectionTitle('المخزون المطابق (الأقرب انتهاءً أولاً)'),
                _StockMatches(request: r),
              ],
              if (isRequester && (r.isPending || r.isApproved))
                TextButton(
                  style: TextButton.styleFrom(foregroundColor: Colors.red),
                  onPressed: () async {
                    if (!await confirm(context, 'إلغاء الطلب؟')) return;
                    try {
                      await ref.read(medicationRepositoryProvider).cancelRequest(id);
                      invalidateMedications(ref.invalidate);
                    } catch (error) {
                      if (context.mounted) showMessage(context, error.toString(), error: true);
                    }
                  },
                  child: const Text('إلغاء الطلب'),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _StockMatches extends ConsumerWidget {
  const _StockMatches({required this.request});

  final MedicationRequest request;

  Future<void> _distribute(BuildContext context, WidgetRef ref, MedicationDonation donation) async {
    final max = donation.quantityRemaining < request.quantityOutstanding
        ? donation.quantityRemaining
        : request.quantityOutstanding;
    final text = await promptText(context, title: 'الكمية المصروفة (الحد الأقصى $max)', hint: '$max');
    if (text == null) return;
    final quantity = int.tryParse(text);
    if (quantity == null || quantity < 1 || quantity > max) {
      if (context.mounted) showMessage(context, 'أدخل كمية بين 1 و $max', error: true);
      return;
    }
    try {
      await ref.read(medicationRepositoryProvider).distribute(
            donationId: donation.id,
            requestId: request.id,
            quantity: quantity,
          );
      invalidateMedications(ref.invalidate);
      if (context.mounted) showMessage(context, 'تم صرف $quantity للمستفيد.');
    } catch (error) {
      if (context.mounted) showMessage(context, error.toString(), error: true);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final matches = ref.watch(medicationMatchesProvider(request.id));
    return AsyncValueView(
      value: matches,
      data: (items) => items.isEmpty
          ? const Padding(
              padding: EdgeInsets.all(12),
              child: Text('لا يوجد مخزون مطابق حالياً.', textAlign: TextAlign.center),
            )
          : Column(
              children: [
                for (final d in items)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: MedicationDonationTile(
                      donation: d,
                      trailing: FilledButton(
                        style: FilledButton.styleFrom(minimumSize: const Size(64, 36)),
                        onPressed: () => _distribute(context, ref, d),
                        child: const Text('صرف'),
                      ),
                    ),
                  ),
              ],
            ),
    );
  }
}
