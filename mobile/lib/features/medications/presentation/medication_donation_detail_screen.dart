import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/utils/formatters.dart';
import '../../../core/widgets/app_image.dart';
import '../../../core/widgets/async_value_view.dart';
import '../../../core/widgets/feedback.dart';
import '../../../core/widgets/status_chip.dart';
import '../../auth/application/auth_controller.dart';
import '../application/medication_providers.dart';
import '../data/medication_repository.dart';
import 'review_actions.dart';

class MedicationDonationDetailScreen extends ConsumerWidget {
  const MedicationDonationDetailScreen({super.key, required this.id});

  final int id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(currentUserProvider);
    final donation = ref.watch(medicationDonationProvider(id));
    return Scaffold(
      appBar: AppBar(title: const Text('تبرع دوائي')),
      body: AsyncValueView(
        value: donation,
        onRetry: () => ref.invalidate(medicationDonationProvider(id)),
        data: (d) {
          final isPharmacy = me?.id == d.pharmacy.id;
          final isDonor = me?.id == d.donor.id;
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              if (d.image != null)
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: AppImage(url: d.image, height: 200, width: double.infinity),
                ),
              const SizedBox(height: 12),
              Row(children: [
                Expanded(
                  child: Text('${d.medicationName} ${d.dosage}',
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold)),
                ),
                StatusChip(status: d.status, label: d.statusDisplay),
              ]),
              const SizedBox(height: 12),
              _row('الشكل', d.form.label),
              _row('الكمية', '${d.quantityRemaining} متبقٍ من ${d.quantity}'),
              _row('تاريخ الانتهاء', '${formatDate(d.expiryDate)} (بعد ${d.daysToExpiry()} يوم)'),
              if (d.storageCondition.isNotEmpty) _row('التخزين', d.storageCondition),
              _row('المتبرع', d.donor.displayName),
              _row('الصيدلية', d.pharmacy.name),
              if (d.pharmacy.address.isNotEmpty) _row('عنوان الصيدلية', d.pharmacy.address),
              if (d.notes.isNotEmpty) _row('ملاحظات', d.notes),
              if (d.reviewNote.isNotEmpty) _row('ملاحظة المراجعة', d.reviewNote),
              const SizedBox(height: 20),
              if (isPharmacy && d.isPending)
                ReviewButtons(
                  approveLabel: 'اعتماد بعد الفحص',
                  onReview: (approve, note) =>
                      ref.read(medicationRepositoryProvider).reviewDonation(id, approve: approve, note: note),
                ),
              if (isDonor && d.isPending)
                TextButton(
                  style: TextButton.styleFrom(foregroundColor: Colors.red),
                  onPressed: () async {
                    if (!await confirm(context, 'إلغاء هذا التبرع؟')) return;
                    try {
                      await ref.read(medicationRepositoryProvider).cancelDonation(id);
                      invalidateMedications(ref.invalidate);
                    } catch (error) {
                      if (context.mounted) showMessage(context, error.toString(), error: true);
                    }
                  },
                  child: const Text('إلغاء التبرع'),
                ),
            ],
          );
        },
      ),
    );
  }

  Widget _row(String label, String value) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(width: 120, child: Text(label, style: const TextStyle(color: Colors.black54))),
            Expanded(child: Text(value)),
          ],
        ),
      );
}
