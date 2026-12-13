import 'package:latlong2/latlong.dart';

import '../../../core/network/paginated.dart';
import '../../../core/utils/json.dart';

enum UserRole {
  individual('فرد'),
  pharmacy('صيدلية'),
  organization('جمعية خيرية'),
  admin('مدير');

  const UserRole(this.label);
  final String label;

  static UserRole fromJson(Object? value) =>
      UserRole.values.firstWhere((role) => role.name == value, orElse: () => UserRole.individual);
}

class AppUser {
  const AppUser({
    required this.id,
    required this.email,
    required this.displayName,
    required this.role,
    required this.isVerified,
    this.firstName = '',
    this.lastName = '',
    this.phone = '',
    this.address = '',
    this.location,
    this.avatar,
    this.verificationNote = '',
    this.isActive = true,
    this.workingHours,
    this.licenseNumber,
    this.dateJoined,
  });

  final int id;
  final String email;
  final String firstName;
  final String lastName;
  final String displayName;
  final UserRole role;
  final String phone;
  final String address;
  final LatLng? location;
  final String? avatar;
  final bool isVerified;
  final String verificationNote;
  final bool isActive;
  final String? workingHours;
  final String? licenseNumber;
  final DateTime? dateJoined;

  bool get isAdmin => role == UserRole.admin;
  bool get isPharmacy => role == UserRole.pharmacy;

  /// Individuals and verified charities can donate and request.
  bool get canDonate =>
      role == UserRole.individual || (role == UserRole.organization && isVerified);

  factory AppUser.fromJson(JsonMap json) {
    final pharmacy = json['pharmacy_profile'] as JsonMap?;
    final organization = json['organization_profile'] as JsonMap?;
    return AppUser(
      id: json['id'] as int,
      email: json['email'] as String? ?? '',
      firstName: json['first_name'] as String? ?? '',
      lastName: json['last_name'] as String? ?? '',
      displayName: json['display_name'] as String? ?? '',
      role: UserRole.fromJson(json['role']),
      phone: json['phone'] as String? ?? '',
      address: json['address'] as String? ?? '',
      location: latLngFromJson(json['location']),
      avatar: json['avatar'] as String?,
      isVerified: json['is_verified'] as bool? ?? false,
      verificationNote: json['verification_note'] as String? ?? '',
      isActive: json['is_active'] as bool? ?? true,
      workingHours: pharmacy?['working_hours'] as String?,
      licenseNumber: (pharmacy ?? organization)?['license_number'] as String?,
      dateJoined: dateFromJson(json['date_joined']),
    );
  }
}

/// Minimal public card of another user (donor, requester, chat participant).
class PublicUser {
  const PublicUser({required this.id, required this.displayName, required this.role, this.isVerified = false, this.avatar});

  final int id;
  final String displayName;
  final UserRole role;
  final bool isVerified;
  final String? avatar;

  factory PublicUser.fromJson(JsonMap json) => PublicUser(
        id: json['id'] as int,
        displayName: json['display_name'] as String? ?? '',
        role: UserRole.fromJson(json['role']),
        isVerified: json['is_verified'] as bool? ?? false,
        avatar: json['avatar'] as String?,
      );
}
