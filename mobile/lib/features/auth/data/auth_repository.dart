import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:latlong2/latlong.dart';

import '../../../core/network/api_client.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/network/paginated.dart';
import '../../../core/storage/token_storage.dart';
import '../../../core/utils/json.dart';
import 'app_user.dart';

class RegistrationData {
  const RegistrationData({
    required this.email,
    required this.password,
    required this.firstName,
    required this.role,
    this.lastName = '',
    this.phone = '',
    this.address = '',
    this.location,
    this.organizationName = '',
    this.licenseNumber = '',
    this.workingHours = '',
    this.licenseFile,
  });

  final String email;
  final String password;
  final String firstName;
  final String lastName;
  final UserRole role;
  final String phone;
  final String address;
  final LatLng? location;
  final String organizationName;
  final String licenseNumber;
  final String workingHours;
  final XFile? licenseFile;
}

class AuthRepository {
  AuthRepository(this._dio, this._storage);

  final Dio _dio;
  final TokenStorage _storage;

  Future<AppUser> login(String email, String password) => guardApi(() async {
        final response = await _dio.post<JsonMap>(
          'auth/login/',
          data: {'email': email.trim(), 'password': password},
        );
        final data = response.data!;
        await _storage.save(access: data['access'] as String, refresh: data['refresh'] as String);
        return AppUser.fromJson(data['user'] as JsonMap);
      });

  Future<void> register(RegistrationData form) => guardApi(() async {
        final fields = <String, dynamic>{
          'email': form.email.trim(),
          'password': form.password,
          'first_name': form.firstName.trim(),
          'last_name': form.lastName.trim(),
          'role': form.role.name,
          'phone': form.phone.trim(),
          'address': form.address.trim(),
          if (form.location != null) 'location': latLngToJsonString(form.location!),
          if (form.role != UserRole.individual) ...{
            'organization_name': form.organizationName.trim(),
            'license_number': form.licenseNumber.trim(),
            'working_hours': form.workingHours.trim(),
          },
        };
        if (form.licenseFile != null) {
          fields['license_file'] = MultipartFile.fromBytes(
            await form.licenseFile!.readAsBytes(),
            filename: form.licenseFile!.name,
          );
        }
        await _dio.post<void>('auth/register/', data: FormData.fromMap(fields));
      });

  /// Returns the signed-in user, or `null` when there is no valid session.
  Future<AppUser?> restoreSession() async {
    if (await _storage.readAccess() == null) return null;
    try {
      return await me();
    } on ApiException catch (error) {
      if (error.isUnauthorized) {
        await _storage.clear();
        return null;
      }
      rethrow;
    }
  }

  Future<AppUser> me() => guardApi(() async {
        final response = await _dio.get<JsonMap>('auth/me/');
        return AppUser.fromJson(response.data!);
      });

  Future<AppUser> updateProfile({
    String? firstName,
    String? lastName,
    String? phone,
    String? address,
    LatLng? location,
    String? workingHours,
    XFile? avatar,
  }) =>
      guardApi(() async {
        final fields = <String, dynamic>{
          'first_name': ?firstName,
          'last_name': ?lastName,
          'phone': ?phone,
          'address': ?address,
          'working_hours': ?workingHours,
          if (location != null) 'location': latLngToJsonString(location),
          if (avatar != null)
            'avatar': MultipartFile.fromBytes(await avatar.readAsBytes(), filename: avatar.name),
        };
        final response = await _dio.patch<JsonMap>('auth/me/', data: FormData.fromMap(fields));
        return AppUser.fromJson(response.data!);
      });

  Future<void> changePassword(String oldPassword, String newPassword) => guardApi(() async {
        await _dio.post<void>(
          'auth/me/password/',
          data: {'old_password': oldPassword, 'new_password': newPassword},
        );
      });

  Future<String?> accessToken() => _storage.readAccess();

  Future<void> logout() => _storage.clear();
}

final authRepositoryProvider = Provider<AuthRepository>(
  (ref) => AuthRepository(ref.watch(dioProvider), ref.watch(tokenStorageProvider)),
);
