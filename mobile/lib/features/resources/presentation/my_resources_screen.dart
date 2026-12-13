import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/widgets/async_value_view.dart';
import '../application/resource_providers.dart';
import 'resource_cards.dart';

class MyResourcesScreen extends ConsumerWidget {
  const MyResourcesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('مواردي'),
          bottom: const TabBar(
            labelColor: Colors.white,
            unselectedLabelColor: Colors.white70,
            indicatorColor: Colors.white,
            tabs: [Tab(text: 'تبرعاتي'), Tab(text: 'طلباتي'), Tab(text: 'حجوزاتي')],
          ),
        ),
        body: TabBarView(
          children: [
            _list(ref, ref.watch(myDonationsProvider('mine')), () => ref.invalidate(myDonationsProvider('mine')),
                (d) => DonationCard(donation: d, showStatus: true), 'لم تتبرع بشيء بعد.'),
            _list(ref, ref.watch(myRequestsProvider), () => ref.invalidate(myRequestsProvider),
                (r) => RequestCard(request: r, showStatus: true), 'ليس لديك طلبات.'),
            _list(ref, ref.watch(myDonationsProvider('reserved')),
                () => ref.invalidate(myDonationsProvider('reserved')),
                (d) => DonationCard(donation: d, showStatus: true), 'لم تحجز أي تبرع.'),
          ],
        ),
      ),
    );
  }

  Widget _list<T>(WidgetRef ref, AsyncValue<List<T>> value, VoidCallback refresh, Widget Function(T) card,
      String empty) {
    return AsyncValueView(
      value: value,
      onRetry: refresh,
      data: (items) => items.isEmpty
          ? EmptyState(icon: Icons.inbox_outlined, message: empty)
          : RefreshIndicator(
              onRefresh: () async => refresh(),
              child: ListView.separated(
                padding: const EdgeInsets.all(12),
                itemCount: items.length,
                separatorBuilder: (_, _) => const SizedBox(height: 8),
                itemBuilder: (_, i) => card(items[i]),
              ),
            ),
    );
  }
}
