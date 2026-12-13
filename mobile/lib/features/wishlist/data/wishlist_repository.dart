import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/network/paginated.dart';

class WishlistItem {
  const WishlistItem({
    required this.id,
    required this.keyword,
    required this.radiusKm,
    required this.isActive,
    this.categoryId,
    this.categoryName,
  });

  final int id;
  final int? categoryId;
  final String? categoryName;
  final String keyword;
  final int radiusKm;
  final bool isActive;

  /// Items without a category also match medicines.
  String get label => [if (keyword.isNotEmpty) keyword, categoryName ?? 'أي تصنيف (يشمل الأدوية)'].join(' • ');

  factory WishlistItem.fromJson(JsonMap json) => WishlistItem(
        id: json['id'] as int,
        categoryId: json['category'] as int?,
        categoryName: json['category_name'] as String?,
        keyword: json['keyword'] as String? ?? '',
        radiusKm: json['radius_km'] as int? ?? 10,
        isActive: json['is_active'] as bool? ?? true,
      );
}

class WishlistRepository {
  WishlistRepository(this._dio);

  final Dio _dio;

  Future<List<WishlistItem>> list() => guardApi(() async {
        final response = await _dio.get<Object>('wishlist/', queryParameters: {'page_size': 100});
        return Paginated.fromJson(response.data, WishlistItem.fromJson).results;
      });

  Future<WishlistItem> add({int? categoryId, String keyword = '', int radiusKm = 10}) => guardApi(() async {
        final response = await _dio.post<JsonMap>(
          'wishlist/',
          data: {'category': categoryId, 'keyword': keyword, 'radius_km': radiusKm},
        );
        return WishlistItem.fromJson(response.data!);
      });

  Future<WishlistItem> setActive(int id, bool active) => guardApi(() async {
        final response = await _dio.patch<JsonMap>('wishlist/$id/', data: {'is_active': active});
        return WishlistItem.fromJson(response.data!);
      });

  Future<void> remove(int id) => guardApi(() => _dio.delete<void>('wishlist/$id/'));
}

final wishlistRepositoryProvider = Provider<WishlistRepository>(
  (ref) => WishlistRepository(ref.watch(dioProvider)),
);
