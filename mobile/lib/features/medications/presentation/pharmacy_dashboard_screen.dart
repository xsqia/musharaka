import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/async_value_view.dart';
import '../../../core/widgets/feedback.dart';
import '../../auth/application/auth_controller.dart';
import '../application/medication_providers.dart';
import 'medication_cards.dart';

class StatTile extends StatelessWidget {
  const StatTile({super.key, required this.label, required this.value, required this.icon, this.color});

  final String label;
  final String value;
  final IconData icon;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = color ?? AppColors.primary;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            Icon(icon, color: c),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(value, style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: c)),
                  Text(label, style: const TextStyle(fontSize: 12, color: Colors.black54)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Pharmacy home: review queue, stock and distribution history.
class PharmacyDashboardScreen extends ConsumerWidget {
  const PharmacyDashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(currentUserProvider)!;
    if (!user.isVerified) {
      return Scaffold(
        appBar: AppBar(title: const Text('لوحة الصيدلية')),
        body: const EmptyState(
          icon: Icons.hourglass_top,
          message: 'حساب الصيدلية قيد المراجعة من الإدارة.\nستتمكن من استقبال الأدوية بعد التوثيق.',
        ),
      );
    }
    return DefaultTabController(
      length: 4,
      child: Scaffold(
        appBar: AppBar(
          title: Text(user.displayName),
          bottom: const TabBar(
            isScrollable: true,
            labelColor: Colors.white,
            unselectedLabelColor: Colors.white70,
            indicatorColor: Colors.white,
            tabs: [Tab(text: 'نظرة عامة'), Tab(text: 'تبرعات للفحص'), Tab(text: 'الطلبات'), Tab(text: 'المخزون')],
          ),
        ),
        body: const TabBarView(children: [_Overview(), _PendingDonations(), _Requests(), _Stock()]),
      ),
    );
  }
}

class _Overview extends ConsumerWidget {
  const _Overview();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final stats = ref.watch(pharmacyStatsProvider);
    final distributions = ref.watch(distributionsProvider);
    return RefreshIndicator(
      onRefresh: () async => invalidateMedications(ref.invalidate),
      child: ListView(
        padding: const EdgeInsets.all(12),
        children: [
          AsyncValueView(
            value: stats,
            data: (s) => GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              childAspectRatio: 2.4,
              mainAxisSpacing: 8,
              crossAxisSpacing: 8,
              children: [
                StatTile(label: 'تبرعات بانتظار الفحص', value: '${s.pendingDonations}', icon: Icons.inventory, color: AppColors.warning),
                StatTile(label: 'طلبات بانتظار المراجعة', value: '${s.pendingRequests}', icon: Icons.pending_actions, color: AppColors.warning),
                StatTile(label: 'أصناف في المخزون', value: '${s.stockItems}', icon: Icons.medication),
                StatTile(label: 'وحدات متوفرة', value: '${s.stockUnits}', icon: Icons.all_inbox),
                StatTile(label: 'تنتهي خلال 30 يوم', value: '${s.expiringSoon}', icon: Icons.warning_amber, color: AppColors.danger),
                StatTile(label: 'عمليات صرف', value: '${s.distributions}', icon: Icons.volunteer_activism, color: AppColors.info),
              ],
            ),
          ),
          const SectionTitle('آخر عمليات الصرف'),
          AsyncValueView(
            value: distributions,
            data: (items) => items.isEmpty
                ? const Padding(padding: EdgeInsets.all(16), child: Text('لا توجد عمليات صرف بعد.'))
                : Column(
                    children: [
                      for (final d in items.take(10))
                        ListTile(
                          leading: const Icon(Icons.outbox),
                          title: Text('${d.medicationName} × ${d.quantity}'),
                          subtitle: Text('${d.requester.displayName} • ${formatDateTime(d.createdAt)}'),
                        ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}

class _PendingDonations extends ConsumerWidget {
  const _PendingDonations();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final items = ref.watch(medicationDonationsProvider('pending'));
    return AsyncValueView(
      value: items,
      onRetry: () => ref.invalidate(medicationDonationsProvider('pending')),
      data: (list) => list.isEmpty
          ? const EmptyState(icon: Icons.fact_check_outlined, message: 'لا توجد تبرعات بانتظار الفحص.')
          : ListView(padding: const EdgeInsets.all(12), children: [for (final d in list) MedicationDonationTile(donation: d)]),
    );
  }
}

class _Requests extends ConsumerWidget {
  const _Requests();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pending = ref.watch(medicationRequestsProvider('pending')).valueOrNull ?? const [];
    final approved = ref.watch(medicationRequestsProvider('approved'));
    return AsyncValueView(
      value: approved,
      onRetry: () => invalidateMedications(ref.invalidate),
      data: (approvedList) {
        final all = [...pending, ...approvedList];
        return all.isEmpty
            ? const EmptyState(icon: Icons.inbox_outlined, message: 'لا توجد طلبات مفتوحة.')
            : ListView(padding: const EdgeInsets.all(12), children: [for (final r in all) MedicationRequestTile(request: r)]);
      },
    );
  }
}

class _Stock extends ConsumerWidget {
  const _Stock();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final items = ref.watch(medicationDonationsProvider('approved'));
    return AsyncValueView(
      value: items,
      onRetry: () => ref.invalidate(medicationDonationsProvider('approved')),
      data: (list) => list.isEmpty
          ? const EmptyState(icon: Icons.medication_outlined, message: 'المخزون فارغ.')
          : ListView(padding: const EdgeInsets.all(12), children: [for (final d in list) MedicationDonationTile(donation: d)]),
    );
  }
}
