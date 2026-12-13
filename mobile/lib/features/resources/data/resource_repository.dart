import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:latlong2/latlong.dart';

import '../../../core/network/api_client.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/network/paginated.dart';
import '../../../core/utils/json.dart';
import 'resource_models.dart';

class NearbyQuery {
  const NearbyQuery({this.center, this.radiusKm, this.categoryId, this.search = '', this.scope});

  final LatLng? center;
  final double? radiusKm;
  final int? categoryId;
  final String search;

  /// `mine` / `reserved` limit results to the current user.
  final String? scope;

  Map<String, dynamic> toParams() => {
        'page_size': 50,
        if (center != null) ...{'lat': center!.latitude, 'lng': center!.longitude},
        'radius': ?radiusKm,
        'category': ?categoryId,
        if (search.isNotEmpty) 'search': search,
        'scope': ?scope,
      };
}

class ResourceRepository {
  ResourceRepository(this._dio);

  final Dio _dio;

  Future<List<Category>> categories() => guardApi(() async {
        final response = await _dio.get<List<dynamic>>('categories/');
        return response.data!.cast<JsonMap>().map(Category.fromJson).toList();
      });

  Future<Paginated<ResourceDonation>> donations(NearbyQuery query) => guardApi(() async {
        final response = await _dio.get<Object>('resource-donations/', queryParameters: query.toParams());
        return Paginated.fromJson(response.data, ResourceDonation.fromJson);
      });

  Future<ResourceDonation> donation(int id) => guardApi(() async {
        final response = await _dio.get<JsonMap>('resource-donations/$id/');
        return ResourceDonation.fromJson(response.data!);
      });

  Future<ResourceDonation> createDonation({
    required int categoryId,
    required String title,
    required String description,
    required int quantity,
    required ItemCondition condition,
    required LatLng location,
    String address = '',
    XFile? image,
  }) =>
      guardApi(() async {
        final form = FormData.fromMap({
          'category': categoryId,
          'title': title,
          'description': description,
          'quantity': quantity,
          'condition': condition.value,
          'location': latLngToJsonString(location),
          'address': address,
          if (image != null) 'image': MultipartFile.fromBytes(await image.readAsBytes(), filename: image.name),
        });
        final response = await _dio.post<JsonMap>('resource-donations/', data: form);
        return ResourceDonation.fromJson(response.data!);
      });

  /// `reserve`, `release`, `complete` or `cancel`.
  Future<ResourceDonation> donationAction(int id, String action) => guardApi(() async {
        final response = await _dio.post<JsonMap>('resource-donations/$id/$action/');
        return ResourceDonation.fromJson(response.data!);
      });

  Future<ResourceDonation> reviewDonation(int id, {required bool approve, String note = ''}) =>
      guardApi(() async {
        final response = await _dio.post<JsonMap>(
          'resource-donations/$id/review/',
          data: {'approve': approve, 'note': note},
        );
        return ResourceDonation.fromJson(response.data!);
      });

  Future<Paginated<ResourceDonation>> pendingReview() => guardApi(() async {
        final response = await _dio.get<Object>(
          'resource-donations/',
          queryParameters: {'status': 'pending_review', 'page_size': 50},
        );
        return Paginated.fromJson(response.data, ResourceDonation.fromJson);
      });

  Future<Paginated<ResourceRequest>> requests(NearbyQuery query) => guardApi(() async {
        final response = await _dio.get<Object>('resource-requests/', queryParameters: query.toParams());
        return Paginated.fromJson(response.data, ResourceRequest.fromJson);
      });

  Future<ResourceRequest> request(int id) => guardApi(() async {
        final response = await _dio.get<JsonMap>('resource-requests/$id/');
        return ResourceRequest.fromJson(response.data!);
      });

  Future<ResourceRequest> createRequest({
    required int categoryId,
    required String title,
    required String description,
    required int quantity,
    required Urgency urgency,
    required LatLng location,
    required int radiusKm,
    String address = '',
  }) =>
      guardApi(() async {
        final response = await _dio.post<JsonMap>('resource-requests/', data: {
          'category': categoryId,
          'title': title,
          'description': description,
          'quantity': quantity,
          'urgency': urgency.name,
          'location': latLngToJson(location),
          'radius_km': radiusKm,
          'address': address,
        });
        return ResourceRequest.fromJson(response.data!);
      });

  Future<List<ResourceDonation>> requestMatches(int id) => guardApi(() async {
        final response = await _dio.get<Object>('resource-requests/$id/matches/');
        return Paginated.fromJson(response.data, ResourceDonation.fromJson).results;
      });

  /// `fulfill` or `cancel`.
  Future<ResourceRequest> requestAction(int id, String action) => guardApi(() async {
        final response = await _dio.post<JsonMap>('resource-requests/$id/$action/');
        return ResourceRequest.fromJson(response.data!);
      });
}

final resourceRepositoryProvider = Provider<ResourceRepository>(
  (ref) => ResourceRepository(ref.watch(dioProvider)),
);
