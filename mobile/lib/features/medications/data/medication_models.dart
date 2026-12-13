import 'package:latlong2/latlong.dart';

import '../../../core/network/paginated.dart';
import '../../../core/utils/json.dart';
import '../../auth/data/app_user.dart';
import '../../resources/data/resource_models.dart' show Urgency;

enum DosageForm {
  tablet('حبوب'),
  capsule('كبسولات'),
  syrup('شراب'),
  injection('حقن'),
  cream('مرهم / كريم'),
  drops('قطرة'),
  inhaler('بخاخ'),
  other('أخرى');

  const DosageForm(this.label);
  final String label;

  static DosageForm fromJson(Object? value) =>
      DosageForm.values.firstWhere((f) => f.name == value, orElse: () => DosageForm.other);
}

class PharmacyBrief {
  const PharmacyBrief({required this.id, required this.name, this.address = '', this.phone = ''});

  final int id;
  final String name;
  final String address;
  final String phone;

  factory PharmacyBrief.fromJson(JsonMap json) => PharmacyBrief(
        id: json['id'] as int,
        name: json['display_name'] as String? ?? '',
        address: json['address'] as String? ?? '',
        phone: json['phone'] as String? ?? '',
      );
}

/// A verified pharmacy as listed for donors (with distance).
class Pharmacy {
  const Pharmacy({
    required this.id,
    required this.name,
    this.address = '',
    this.phone = '',
    this.workingHours = '',
    this.location,
    this.distanceKm,
  });

  final int id;
  final String name;
  final String address;
  final String phone;
  final String workingHours;
  final LatLng? location;
  final double? distanceKm;

  factory Pharmacy.fromJson(JsonMap json) => Pharmacy(
        id: json['id'] as int,
        name: json['pharmacy_name'] as String? ?? '',
        address: json['address'] as String? ?? '',
        phone: json['phone'] as String? ?? '',
        workingHours: json['working_hours'] as String? ?? '',
        location: latLngFromJson(json['location']),
        distanceKm: toDouble(json['distance_km']),
      );
}

class MedicationDonation {
  const MedicationDonation({
    required this.id,
    required this.donor,
    required this.pharmacy,
    required this.medicationName,
    required this.dosage,
    required this.form,
    required this.quantity,
    required this.quantityRemaining,
    required this.expiryDate,
    required this.status,
    required this.statusDisplay,
    this.storageCondition = '',
    this.notes = '',
    this.image,
    this.reviewNote = '',
    this.createdAt,
  });

  final int id;
  final PublicUser donor;
  final PharmacyBrief pharmacy;
  final String medicationName;
  final String dosage;
  final DosageForm form;
  final int quantity;
  final int quantityRemaining;
  final DateTime expiryDate;
  final String storageCondition;
  final String notes;
  final String? image;
  final String status;
  final String statusDisplay;
  final String reviewNote;
  final DateTime? createdAt;

  bool get isPending => status == 'pending';

  int daysToExpiry([DateTime? today]) {
    final now = today ?? DateTime.now();
    return expiryDate.difference(DateTime(now.year, now.month, now.day)).inDays;
  }

  factory MedicationDonation.fromJson(JsonMap json) => MedicationDonation(
        id: json['id'] as int,
        donor: PublicUser.fromJson(json['donor'] as JsonMap),
        pharmacy: PharmacyBrief.fromJson(json['pharmacy_detail'] as JsonMap),
        medicationName: json['medication_name'] as String,
        dosage: json['dosage'] as String? ?? '',
        form: DosageForm.fromJson(json['form']),
        quantity: json['quantity'] as int,
        quantityRemaining: json['quantity_remaining'] as int? ?? 0,
        expiryDate: DateTime.parse(json['expiry_date'] as String),
        storageCondition: json['storage_condition'] as String? ?? '',
        notes: json['notes'] as String? ?? '',
        image: json['image'] as String?,
        status: json['status'] as String,
        statusDisplay: json['status_display'] as String? ?? '',
        reviewNote: json['review_note'] as String? ?? '',
        createdAt: dateFromJson(json['created_at']),
      );
}

class MedicationRequest {
  const MedicationRequest({
    required this.id,
    required this.requester,
    required this.pharmacy,
    required this.medicationName,
    required this.quantity,
    required this.quantityFulfilled,
    required this.reason,
    required this.urgency,
    required this.status,
    required this.statusDisplay,
    this.dosage = '',
    this.prescription,
    this.reviewNote = '',
    this.createdAt,
  });

  final int id;
  final PublicUser requester;
  final PharmacyBrief pharmacy;
  final String medicationName;
  final String dosage;
  final int quantity;
  final int quantityFulfilled;
  final String reason;
  final String? prescription;
  final Urgency urgency;
  final String status;
  final String statusDisplay;
  final String reviewNote;
  final DateTime? createdAt;

  int get quantityOutstanding => quantity - quantityFulfilled;
  bool get isPending => status == 'pending';
  bool get isApproved => status == 'approved';

  factory MedicationRequest.fromJson(JsonMap json) => MedicationRequest(
        id: json['id'] as int,
        requester: PublicUser.fromJson(json['requester'] as JsonMap),
        pharmacy: PharmacyBrief.fromJson(json['pharmacy_detail'] as JsonMap),
        medicationName: json['medication_name'] as String,
        dosage: json['dosage'] as String? ?? '',
        quantity: json['quantity'] as int,
        quantityFulfilled: json['quantity_fulfilled'] as int? ?? 0,
        reason: json['reason'] as String? ?? '',
        prescription: json['prescription'] as String?,
        urgency: Urgency.fromJson(json['urgency']),
        status: json['status'] as String,
        statusDisplay: json['status_display'] as String? ?? '',
        reviewNote: json['review_note'] as String? ?? '',
        createdAt: dateFromJson(json['created_at']),
      );
}

class Distribution {
  const Distribution({
    required this.id,
    required this.medicationName,
    required this.quantity,
    required this.requester,
    required this.pharmacy,
    this.notes = '',
    this.createdAt,
  });

  final int id;
  final String medicationName;
  final int quantity;
  final PublicUser requester;
  final PharmacyBrief pharmacy;
  final String notes;
  final DateTime? createdAt;

  factory Distribution.fromJson(JsonMap json) => Distribution(
        id: json['id'] as int,
        medicationName: json['medication_name'] as String? ?? '',
        quantity: json['quantity'] as int,
        requester: PublicUser.fromJson(json['requester'] as JsonMap),
        pharmacy: PharmacyBrief.fromJson(json['pharmacy_detail'] as JsonMap),
        notes: json['notes'] as String? ?? '',
        createdAt: dateFromJson(json['created_at']),
      );
}

class PharmacyStats {
  const PharmacyStats({
    required this.pendingDonations,
    required this.pendingRequests,
    required this.approvedRequests,
    required this.stockItems,
    required this.stockUnits,
    required this.expiringSoon,
    required this.distributions,
  });

  final int pendingDonations;
  final int pendingRequests;
  final int approvedRequests;
  final int stockItems;
  final int stockUnits;
  final int expiringSoon;
  final int distributions;

  factory PharmacyStats.fromJson(JsonMap json) => PharmacyStats(
        pendingDonations: json['pending_donations'] as int? ?? 0,
        pendingRequests: json['pending_requests'] as int? ?? 0,
        approvedRequests: json['approved_requests'] as int? ?? 0,
        stockItems: json['stock_items'] as int? ?? 0,
        stockUnits: json['stock_units'] as int? ?? 0,
        expiringSoon: json['expiring_soon'] as int? ?? 0,
        distributions: (json['distributions'] as JsonMap?)?['count'] as int? ?? 0,
      );
}
