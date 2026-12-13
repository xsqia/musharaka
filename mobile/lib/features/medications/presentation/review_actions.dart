import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/widgets/feedback.dart';
import '../application/medication_providers.dart';

/// Approve / reject buttons used by the pharmacy for donations and requests.
class ReviewButtons extends ConsumerWidget {
  const ReviewButtons({super.key, required this.onReview, this.approveLabel = 'قبول'});

  final Future<void> Function(bool approve, String note) onReview;
  final String approveLabel;

  Future<void> _run(BuildContext context, WidgetRef ref, bool approve) async {
    var note = '';
    if (!approve) {
      final reason = await promptText(context, title: 'سبب الرفض', hint: 'مثال: العبوة مفتوحة');
      if (reason == null) return;
      note = reason;
    }
    try {
      await onReview(approve, note);
      invalidateMedications(ref.invalidate);
      if (context.mounted) showMessage(context, approve ? 'تم القبول.' : 'تم الرفض.');
    } catch (error) {
      if (context.mounted) showMessage(context, error.toString(), error: true);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Row(
      children: [
        Expanded(
          child: FilledButton.icon(
            onPressed: () => _run(context, ref, true),
            icon: const Icon(Icons.check),
            label: Text(approveLabel),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: OutlinedButton.icon(
            style: OutlinedButton.styleFrom(foregroundColor: Colors.red),
            onPressed: () => _run(context, ref, false),
            icon: const Icon(Icons.close),
            label: const Text('رفض'),
          ),
        ),
      ],
    );
  }
}
