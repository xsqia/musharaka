import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:musharaka/features/resources/application/resource_providers.dart';
import 'package:musharaka/features/resources/data/resource_repository.dart';

void main() {
  test('explore filter updates immutably and clamps the radius', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final notifier = container.read(exploreFilterProvider.notifier);

    notifier
      ..setCategory(3)
      ..setSearch('  كرسي ')
      ..setRadius(500)
      ..setMode(ExploreMode.requests);
    var filter = container.read(exploreFilterProvider);
    expect(filter.categoryId, 3);
    expect(filter.search, 'كرسي');
    expect(filter.radiusKm, 100);
    expect(filter.mode, ExploreMode.requests);

    notifier.setCategory(null);
    filter = container.read(exploreFilterProvider);
    expect(filter.categoryId, isNull);
    expect(filter.search, 'كرسي');
  });

  test('NearbyQuery only sends set parameters', () {
    expect(const NearbyQuery(scope: 'mine').toParams(), {'page_size': 50, 'scope': 'mine'});
    final params = const NearbyQuery(radiusKm: 5, categoryId: 2, search: 'x').toParams();
    expect(params, containsPair('radius', 5.0));
    expect(params, containsPair('category', 2));
    expect(params, isNot(contains('lat')));
  });
}
