import 'package:latlong2/latlong.dart';

import '../../../core/network/paginated.dart';
import '../../../core/utils/json.dart';
import '../../auth/data/app_user.dart';

class Category {
  const Category({required this.id, required this.name, required this.icon, this.requiresReview = false});

  final int id;
  final String name;
  final String icon;
  final bool requiresReview;

  factory Category.fromJson(JsonMap json) => Category(
        id: json['id'] as int,
        name: json['name'] as String,
        icon: json['icon'] as String? ?? 'category',
        requiresReview: json['requires_review'] as bool? ?? false,
      );
}

enum ItemCondition {
  newItem('new', 'جديد'),
  good('good', 'جيد'),
  used('used', 'مستعمل');

  const ItemCondition(this.value, this.label);
  final String value;
  final String label;

  static ItemCondition fromJson(Object? value) =>
      ItemCondition.values.firstWhere((c) => c.value == value, orElse: () => ItemCondition.good);
}

enum Urgency {
  low('عادي'),
  medium('متوسط'),
  high('عاجل');

  const Urgency(this.label);
  final String label;

  static Urgency fromJson(Object? value) =>
      Urgency.values.firstWhere((u) => u.name == value, orElse: () => Urgency.medium);
}

class ResourceDonation {
  const ResourceDonation({
    required this.id,
    required this.donor,
    required this.categoryId,
    required this.categoryName,
    required this.title,
    required this.description,
    required this.quantity,
    required this.condition,
    required this.location,
    required this.address,
    required this.status,
    required this.statusDisplay,
    this.image,
    this.reservedBy,
    this.reviewNote = '',
    this.distanceKm,
    this.createdAt,
  });

  final int id;
  final PublicUser donor;
  final int categoryId;
  final String categoryName;
  final String title;
  final String description;
  final int quantity;
  final ItemCondition condition;
  final String? image;
  final LatLng location;
  final String address;
  final String status;
  final String statusDisplay;
  final PublicUser? reservedBy;
  final String reviewNote;
  final double? distanceKm;
  final DateTime? createdAt;

  bool get isAvailable => status == 'available';
  bool get isReserved => status == 'reserved';

  factory ResourceDonation.fromJson(JsonMap json) => ResourceDonation(
        id: json['id'] as int,
        donor: PublicUser.fromJson(json['donor'] as JsonMap),
        categoryId: json['category'] as int,
        categoryName: json['category_name'] as String? ?? '',
        title: json['title'] as String,
        description: json['description'] as String? ?? '',
        quantity: json['quantity'] as int? ?? 1,
        condition: ItemCondition.fromJson(json['condition']),
        image: json['image'] as String?,
        location: latLngFromJson(json['location'])!,
        address: json['address'] as String? ?? '',
        status: json['status'] as String,
        statusDisplay: json['status_display'] as String? ?? json['status'] as String,
        reservedBy: json['reserved_by'] == null ? null : PublicUser.fromJson(json['reserved_by'] as JsonMap),
        reviewNote: json['review_note'] as String? ?? '',
        distanceKm: toDouble(json['distance_km']),
        createdAt: dateFromJson(json['created_at']),
      );
}

class ResourceRequest {
  const ResourceRequest({
    required this.id,
    required this.requester,
    required this.categoryId,
    required this.categoryName,
    required this.title,
    required this.description,
    required this.quantity,
    required this.urgency,
    required this.location,
    required this.address,
    required this.radiusKm,
    required this.status,
    required this.statusDisplay,
    this.distanceKm,
    this.createdAt,
  });

  final int id;
  final PublicUser requester;
  final int categoryId;
  final String categoryName;
  final String title;
  final String description;
  final int quantity;
  final Urgency urgency;
  final LatLng location;
  final String address;
  final int radiusKm;
  final String status;
  final String statusDisplay;
  final double? distanceKm;
  final DateTime? createdAt;

  bool get isOpen => status == 'open';

  factory ResourceRequest.fromJson(JsonMap json) => ResourceRequest(
        id: json['id'] as int,
        requester: PublicUser.fromJson(json['requester'] as JsonMap),
        categoryId: json['category'] as int,
        categoryName: json['category_name'] as String? ?? '',
        title: json['title'] as String,
        description: json['description'] as String? ?? '',
        quantity: json['quantity'] as int? ?? 1,
        urgency: Urgency.fromJson(json['urgency']),
        location: latLngFromJson(json['location'])!,
        address: json['address'] as String? ?? '',
        radiusKm: json['radius_km'] as int? ?? 5,
        status: json['status'] as String,
        statusDisplay: json['status_display'] as String? ?? json['status'] as String,
        distanceKm: toDouble(json['distance_km']),
        createdAt: dateFromJson(json['created_at']),
      );
}
