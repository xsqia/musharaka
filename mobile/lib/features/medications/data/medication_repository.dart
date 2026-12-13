import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:latlong2/latlong.dart';

import '../../../core/network/api_client.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/network/paginated.dart';
import '../../../core/utils/json.dart';
import '../../resources/data/resource_models.dart' show Urgency;
import 'medication_models.dart';

class MedicationRepository {
  MedicationRepository(this._dio);

  final Dio _dio;

  Future<List<Pharmacy>> pharmacies({LatLng? near, double radiusKm = 20}) => guardApi(() async {
        final response = await _dio.get<Object>('auth/pharmacies/', queryParameters: {
          'page_size': 50,
          if (near != null) ...{'lat': near.latitude, 'lng': near.longitude, 'radius': radiusKm},
        });
        return Paginated.fromJson(response.data, Pharmacy.fromJson).results;
      });

  Future<List<MedicationDonation>> donations({String? status}) => guardApi(() async {
        final response = await _dio.get<Object>(
          'medications/donations/',
          queryParameters: {'page_size': 50, 'status': ?status},
        );
        return Paginated.fromJson(response.data, MedicationDonation.fromJson).results;
      });

  Future<MedicationDonation> donation(int id) => guardApi(() async {
        final response = await _dio.get<JsonMap>('medications/donations/$id/');
        return MedicationDonation.fromJson(response.data!);
      });

  Future<MedicationDonation> createDonation({
    required int pharmacyId,
    required String medicationName,
    required String dosage,
    required DosageForm form,
    required int quantity,
    required DateTime expiryDate,
    String storageCondition = '',
    String notes = '',
    XFile? image,
  }) =>
      guardApi(() async {
        final data = FormData.fromMap({
          'pharmacy': pharmacyId,
          'medication_name': medicationName,
          'dosage': dosage,
          'form': form.name,
          'quantity': quantity,
          'expiry_date': dateToJson(expiryDate),
          'storage_condition': storageCondition,
          'notes': notes,
          if (image != null) 'image': MultipartFile.fromBytes(await image.readAsBytes(), filename: image.name),
        });
        final response = await _dio.post<JsonMap>('medications/donations/', data: data);
        return MedicationDonation.fromJson(response.data!);
      });

  Future<MedicationDonation> reviewDonation(int id, {required bool approve, String note = ''}) =>
      guardApi(() async {
        final response = await _dio.post<JsonMap>(
          'medications/donations/$id/review/',
          data: {'approve': approve, 'note': note},
        );
        return MedicationDonation.fromJson(response.data!);
      });

  Future<MedicationDonation> cancelDonation(int id) => guardApi(() async {
        final response = await _dio.post<JsonMap>('medications/donations/$id/cancel/');
        return MedicationDonation.fromJson(response.data!);
      });

  Future<List<MedicationRequest>> requests({String? status}) => guardApi(() async {
        final response = await _dio.get<Object>(
          'medications/requests/',
          queryParameters: {'page_size': 50, 'status': ?status},
        );
        return Paginated.fromJson(response.data, MedicationRequest.fromJson).results;
      });

  Future<MedicationRequest> request(int id) => guardApi(() async {
        final response = await _dio.get<JsonMap>('medications/requests/$id/');
        return MedicationRequest.fromJson(response.data!);
      });

  Future<MedicationRequest> createRequest({
    required int pharmacyId,
    required String medicationName,
    required int quantity,
    required String reason,
    required Urgency urgency,
    String dosage = '',
    XFile? prescription,
  }) =>
      guardApi(() async {
        final data = FormData.fromMap({
          'pharmacy': pharmacyId,
          'medication_name': medicationName,
          'dosage': dosage,
          'quantity': quantity,
          'reason': reason,
          'urgency': urgency.name,
          if (prescription != null)
            'prescription': MultipartFile.fromBytes(await prescription.readAsBytes(), filename: prescription.name),
        });
        final response = await _dio.post<JsonMap>('medications/requests/', data: data);
        return MedicationRequest.fromJson(response.data!);
      });

  Future<MedicationRequest> reviewRequest(int id, {required bool approve, String note = ''}) =>
      guardApi(() async {
        final response = await _dio.post<JsonMap>(
          'medications/requests/$id/review/',
          data: {'approve': approve, 'note': note},
        );
        return MedicationRequest.fromJson(response.data!);
      });

  Future<MedicationRequest> cancelRequest(int id) => guardApi(() async {
        final response = await _dio.post<JsonMap>('medications/requests/$id/cancel/');
        return MedicationRequest.fromJson(response.data!);
      });

  Future<List<MedicationDonation>> matches(int requestId) => guardApi(() async {
        final response = await _dio.get<List<dynamic>>('medications/requests/$requestId/matches/');
        return response.data!.cast<JsonMap>().map(MedicationDonation.fromJson).toList();
      });

  Future<Distribution> distribute({
    required int donationId,
    required int requestId,
    required int quantity,
    String notes = '',
  }) =>
      guardApi(() async {
        final response = await _dio.post<JsonMap>('medications/distributions/', data: {
          'donation': donationId,
          'request': requestId,
          'quantity': quantity,
          'notes': notes,
        });
        return Distribution.fromJson(response.data!);
      });

  Future<List<Distribution>> distributions() => guardApi(() async {
        final response = await _dio.get<Object>('medications/distributions/', queryParameters: {'page_size': 50});
        return Paginated.fromJson(response.data, Distribution.fromJson).results;
      });

  Future<PharmacyStats> pharmacyStats() => guardApi(() async {
        final response = await _dio.get<JsonMap>('medications/pharmacy-stats/');
        return PharmacyStats.fromJson(response.data!);
      });
}

final medicationRepositoryProvider = Provider<MedicationRepository>(
  (ref) => MedicationRepository(ref.watch(dioProvider)),
);
