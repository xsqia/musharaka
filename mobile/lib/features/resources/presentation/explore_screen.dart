import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/location/location_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/async_value_view.dart';
import '../../../core/widgets/map_widgets.dart';
import '../../auth/application/auth_controller.dart';
import '../application/resource_providers.dart';
import 'resource_cards.dart';

class ExploreScreen extends ConsumerWidget {
  const ExploreScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final filter = ref.watch(exploreFilterProvider);
    final notifier = ref.read(exploreFilterProvider.notifier);
    final canDonate = ref.watch(currentUserProvider)?.canDonate ?? false;
    final isDonations = filter.mode == ExploreMode.donations;

    return Scaffold(
      appBar: AppBar(
        title: const Text('استكشف القريب منك'),
        actions: [
          IconButton(
            tooltip: filter.showMap ? 'عرض كقائمة' : 'عرض على الخريطة',
            onPressed: notifier.toggleMap,
            icon: Icon(filter.showMap ? Icons.view_list : Icons.map_outlined),
          ),
        ],
      ),
      floatingActionButton: canDonate
          ? FloatingActionButton.extended(
              heroTag: 'explore-add',
              onPressed: () => context.push(isDonations ? '/resources/donations/new' : '/resources/requests/new'),
              icon: const Icon(Icons.add),
              label: Text(isDonations ? 'تبرع' : 'اطلب'),
            )
          : null,
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
            child: SegmentedButton<ExploreMode>(
              segments: const [
                ButtonSegment(value: ExploreMode.donations, label: Text('تبرعات متاحة'), icon: Icon(Icons.card_giftcard)),
                ButtonSegment(value: ExploreMode.requests, label: Text('طلبات المحتاجين'), icon: Icon(Icons.front_hand)),
              ],
              selected: {filter.mode},
              onSelectionChanged: (s) => notifier.setMode(s.first),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
            child: TextField(
              decoration: const InputDecoration(hintText: 'ابحث...', prefixIcon: Icon(Icons.search), isDense: true),
              onSubmitted: notifier.setSearch,
            ),
          ),
          const _CategoryChips(),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              children: [
                const Icon(Icons.radar, size: 18, color: AppColors.primary),
                Text(' ضمن ${filter.radiusKm.round()} كم'),
                Expanded(
                  child: Slider(
                    value: filter.radiusKm,
                    min: 1,
                    max: 50,
                    divisions: 49,
                    label: '${filter.radiusKm.round()} كم',
                    onChanged: notifier.setRadius,
                  ),
                ),
              ],
            ),
          ),
          Expanded(child: filter.showMap ? const _ExploreMap() : const _ExploreList()),
        ],
      ),
    );
  }
}

class _CategoryChips extends ConsumerWidget {
  const _CategoryChips();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final categories = ref.watch(categoriesProvider).valueOrNull ?? const [];
    final selected = ref.watch(exploreFilterProvider.select((f) => f.categoryId));
    return SizedBox(
      height: 52,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        children: [
          ChoiceChip(
            label: const Text('الكل'),
            selected: selected == null,
            onSelected: (_) => ref.read(exploreFilterProvider.notifier).setCategory(null),
          ),
          for (final category in categories)
            Padding(
              padding: const EdgeInsetsDirectional.only(start: 6),
              child: ChoiceChip(
                label: Text(category.name),
                selected: selected == category.id,
                onSelected: (_) => ref.read(exploreFilterProvider.notifier).setCategory(category.id),
              ),
            ),
        ],
      ),
    );
  }
}

class _ExploreList extends ConsumerWidget {
  const _ExploreList();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDonations = ref.watch(exploreFilterProvider.select((f) => f.mode)) == ExploreMode.donations;
    if (isDonations) {
      final donations = ref.watch(nearbyDonationsProvider);
      return RefreshIndicator(
        onRefresh: () => ref.refresh(nearbyDonationsProvider.future),
        child: AsyncValueView(
          value: donations,
          onRetry: () => ref.invalidate(nearbyDonationsProvider),
          data: (items) => items.isEmpty
              ? const EmptyState(icon: Icons.search_off, message: 'لا توجد تبرعات قريبة حالياً.\nجرّب توسيع نطاق البحث.')
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(12, 4, 12, 96),
                  itemCount: items.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (_, i) => DonationCard(donation: items[i]),
                ),
        ),
      );
    }
    final requests = ref.watch(nearbyRequestsProvider);
    return RefreshIndicator(
      onRefresh: () => ref.refresh(nearbyRequestsProvider.future),
      child: AsyncValueView(
        value: requests,
        onRetry: () => ref.invalidate(nearbyRequestsProvider),
        data: (items) => items.isEmpty
            ? const EmptyState(icon: Icons.search_off, message: 'لا توجد طلبات قريبة حالياً.')
            : ListView.separated(
                padding: const EdgeInsets.fromLTRB(12, 4, 12, 96),
                itemCount: items.length,
                separatorBuilder: (_, _) => const SizedBox(height: 8),
                itemBuilder: (_, i) => RequestCard(request: items[i]),
              ),
      ),
    );
  }
}

class _ExploreMap extends ConsumerWidget {
  const _ExploreMap();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final center = ref.watch(currentLocationProvider).valueOrNull ?? defaultLocation;
    final isDonations = ref.watch(exploreFilterProvider.select((f) => f.mode)) == ExploreMode.donations;
    final markers = isDonations
        ? [
            for (final d in ref.watch(nearbyDonationsProvider).valueOrNull ?? const [])
              pinMarker(
                d.location,
                color: AppColors.primary,
                icon: Icons.card_giftcard,
                onTap: () => context.push('/resources/donations/${d.id}'),
              ),
          ]
        : [
            for (final r in ref.watch(nearbyRequestsProvider).valueOrNull ?? const [])
              pinMarker(
                r.location,
                color: AppColors.info,
                icon: Icons.front_hand,
                onTap: () => context.push('/resources/requests/${r.id}'),
              ),
          ];
    return FlutterMap(
      options: MapOptions(initialCenter: center, initialZoom: 13),
      children: [
        osmTiles(),
        MarkerLayer(markers: [pinMarker(center, color: Colors.redAccent, icon: Icons.person_pin_circle), ...markers]),
      ],
    );
  }
}
