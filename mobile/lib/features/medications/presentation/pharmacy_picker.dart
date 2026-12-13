import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/utils/formatters.dart';
import '../application/medication_providers.dart';

/// Dropdown of verified pharmacies, nearest first.
class PharmacyPicker extends ConsumerWidget {
  const PharmacyPicker({super.key, required this.value, required this.onChanged});

  final int? value;
  final ValueChanged<int?> onChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pharmacies = ref.watch(nearbyPharmaciesProvider);
    return pharmacies.when(
      loading: () => const LinearProgressIndicator(),
      error: (e, _) => Text(e.toString(), style: const TextStyle(color: Colors.red)),
      data: (items) => items.isEmpty
          ? const Text('لا توجد صيدليات معتمدة بعد.', style: TextStyle(color: Colors.red))
          : DropdownButtonFormField<int>(
              initialValue: value,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'الصيدلية المعتمدة', prefixIcon: Icon(Icons.local_pharmacy)),
              items: [
                for (final p in items)
                  DropdownMenuItem(
                    value: p.id,
                    child: Text(
                      '${p.name}${p.distanceKm != null ? ' (${formatDistance(p.distanceKm)})' : ''}',
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
              ],
              onChanged: onChanged,
              validator: (v) => v == null ? 'اختر الصيدلية' : null,
            ),
    );
  }
}
