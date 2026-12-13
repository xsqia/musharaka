import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/widgets/async_value_view.dart';
import '../application/medication_providers.dart';
import 'medication_cards.dart';

/// Donor / beneficiary view of their own medication donations and requests.
class MyMedicationsScreen extends ConsumerWidget {
  const MyMedicationsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final donations = ref.watch(medicationDonationsProvider(null));
    final requests = ref.watch(medicationRequestsProvider(null));
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('أدويتي'),
          bottom: const TabBar(
            labelColor: Colors.white,
            unselectedLabelColor: Colors.white70,
            indicatorColor: Colors.white,
            tabs: [Tab(text: 'تبرعاتي الدوائية'), Tab(text: 'طلباتي الدوائية')],
          ),
        ),
        body: TabBarView(
          children: [
            AsyncValueView(
              value: donations,
              onRetry: () => ref.invalidate(medicationDonationsProvider(null)),
              data: (items) => items.isEmpty
                  ? EmptyState(
                      icon: Icons.medication_outlined,
                      message: 'لم تتبرع بأي دواء بعد.',
                      action: FilledButton(
                        onPressed: () => context.push('/medications/donate'),
                        child: const Text('تبرع بدواء'),
                      ),
                    )
                  : ListView(
                      padding: const EdgeInsets.all(12),
                      children: [for (final d in items) MedicationDonationTile(donation: d)],
                    ),
            ),
            AsyncValueView(
              value: requests,
              onRetry: () => ref.invalidate(medicationRequestsProvider(null)),
              data: (items) => items.isEmpty
                  ? EmptyState(
                      icon: Icons.healing_outlined,
                      message: 'ليس لديك طلبات أدوية.',
                      action: FilledButton(
                        onPressed: () => context.push('/medications/request'),
                        child: const Text('اطلب دواء'),
                      ),
                    )
                  : ListView(
                      padding: const EdgeInsets.all(12),
                      children: [for (final r in items) MedicationRequestTile(request: r)],
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
