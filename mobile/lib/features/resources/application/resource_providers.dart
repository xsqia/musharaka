import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/location/location_service.dart';
import '../data/resource_models.dart';
import '../data/resource_repository.dart';

final categoriesProvider = FutureProvider<List<Category>>(
  (ref) => ref.watch(resourceRepositoryProvider).categories(),
);

enum ExploreMode { donations, requests }

/// Filters chosen on the explore screen.
class ExploreFilter {
  const ExploreFilter({
    this.mode = ExploreMode.donations,
    this.categoryId,
    this.search = '',
    this.radiusKm = 5,
    this.showMap = false,
  });

  final ExploreMode mode;
  final int? categoryId;
  final String search;
  final double radiusKm;
  final bool showMap;

  ExploreFilter copyWith({
    ExploreMode? mode,
    int? Function()? categoryId,
    String? search,
    double? radiusKm,
    bool? showMap,
  }) =>
      ExploreFilter(
        mode: mode ?? this.mode,
        categoryId: categoryId != null ? categoryId() : this.categoryId,
        search: search ?? this.search,
        radiusKm: radiusKm ?? this.radiusKm,
        showMap: showMap ?? this.showMap,
      );
}

class ExploreFilterNotifier extends Notifier<ExploreFilter> {
  @override
  ExploreFilter build() => const ExploreFilter();

  void setMode(ExploreMode mode) => state = state.copyWith(mode: mode);
  void setCategory(int? id) => state = state.copyWith(categoryId: () => id);
  void setSearch(String text) => state = state.copyWith(search: text.trim());
  void setRadius(double km) => state = state.copyWith(radiusKm: km.clamp(1, 100).toDouble());
  void toggleMap() => state = state.copyWith(showMap: !state.showMap);
}

final exploreFilterProvider = NotifierProvider<ExploreFilterNotifier, ExploreFilter>(ExploreFilterNotifier.new);

Future<NearbyQuery> _nearbyQuery(Ref ref) async {
  final filter = ref.watch(exploreFilterProvider);
  final center = await ref.watch(currentLocationProvider.future);
  return NearbyQuery(
    center: center,
    radiusKm: filter.radiusKm,
    categoryId: filter.categoryId,
    search: filter.search,
  );
}

final nearbyDonationsProvider = FutureProvider.autoDispose<List<ResourceDonation>>((ref) async {
  final query = await _nearbyQuery(ref);
  return (await ref.watch(resourceRepositoryProvider).donations(query)).results;
});

final nearbyRequestsProvider = FutureProvider.autoDispose<List<ResourceRequest>>((ref) async {
  final query = await _nearbyQuery(ref);
  return (await ref.watch(resourceRepositoryProvider).requests(query)).results;
});

/// `mine` or `reserved`.
final myDonationsProvider = FutureProvider.autoDispose.family<List<ResourceDonation>, String>(
  (ref, scope) async =>
      (await ref.watch(resourceRepositoryProvider).donations(NearbyQuery(scope: scope))).results,
);

final myRequestsProvider = FutureProvider.autoDispose<List<ResourceRequest>>(
  (ref) async =>
      (await ref.watch(resourceRepositoryProvider).requests(const NearbyQuery(scope: 'mine'))).results,
);

final donationDetailProvider = FutureProvider.autoDispose.family<ResourceDonation, int>(
  (ref, id) => ref.watch(resourceRepositoryProvider).donation(id),
);

final requestDetailProvider = FutureProvider.autoDispose.family<ResourceRequest, int>(
  (ref, id) => ref.watch(resourceRepositoryProvider).request(id),
);

final requestMatchesProvider = FutureProvider.autoDispose.family<List<ResourceDonation>, int>(
  (ref, id) => ref.watch(resourceRepositoryProvider).requestMatches(id),
);

final pendingResourceReviewsProvider = FutureProvider.autoDispose<List<ResourceDonation>>(
  (ref) async => (await ref.watch(resourceRepositoryProvider).pendingReview()).results,
);

/// Call after any change to donations/requests so every list refreshes:
/// `invalidateResources(ref.invalidate)` works from both widgets and providers.
void invalidateResources(void Function(ProviderOrFamily provider) invalidate) {
  for (final provider in <ProviderOrFamily>[
    nearbyDonationsProvider,
    nearbyRequestsProvider,
    myDonationsProvider,
    myRequestsProvider,
    donationDetailProvider,
    requestDetailProvider,
    requestMatchesProvider,
    pendingResourceReviewsProvider,
  ]) {
    invalidate(provider);
  }
}
