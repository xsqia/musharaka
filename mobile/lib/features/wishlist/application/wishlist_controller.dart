import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/wishlist_repository.dart';

class WishlistController extends AutoDisposeAsyncNotifier<List<WishlistItem>> {
  WishlistRepository get _repository => ref.read(wishlistRepositoryProvider);

  @override
  Future<List<WishlistItem>> build() => _repository.list();

  Future<void> add({int? categoryId, String keyword = '', int radiusKm = 10}) async {
    final item = await _repository.add(categoryId: categoryId, keyword: keyword, radiusKm: radiusKm);
    state = AsyncData([item, ...state.valueOrNull ?? const []]);
  }

  Future<void> toggle(WishlistItem item) async {
    final updated = await _repository.setActive(item.id, !item.isActive);
    state = AsyncData([for (final i in state.valueOrNull ?? const <WishlistItem>[]) i.id == item.id ? updated : i]);
  }

  Future<void> remove(int id) async {
    final previous = state.valueOrNull ?? const <WishlistItem>[];
    state = AsyncData(previous.where((i) => i.id != id).toList());
    try {
      await _repository.remove(id);
    } catch (_) {
      state = AsyncData(previous); // roll back the optimistic update
      rethrow;
    }
  }
}

final wishlistControllerProvider =
    AutoDisposeAsyncNotifierProvider<WishlistController, List<WishlistItem>>(WishlistController.new);
