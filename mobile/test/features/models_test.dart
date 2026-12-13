import 'package:flutter_test/flutter_test.dart';
import 'package:musharaka/features/auth/data/app_user.dart';
import 'package:musharaka/features/medications/data/medication_models.dart';
import 'package:musharaka/features/medications/presentation/medication_donate_screen.dart';
import 'package:musharaka/features/notifications/data/notification_repository.dart';
import 'package:musharaka/features/notifications/presentation/notifications_screen.dart';
import 'package:musharaka/features/resources/data/resource_models.dart';

import '../helpers/fake_http.dart';

void main() {
  test('AppUser parses role, location and permissions', () {
    final user = AppUser.fromJson(userJson());
    expect(user.role, UserRole.individual);
    expect(user.location!.latitude, 33.51);
    expect(user.canDonate, isTrue);

    final unverifiedCharity = AppUser.fromJson(userJson(role: 'organization', verified: false));
    expect(unverifiedCharity.canDonate, isFalse);
    expect(AppUser.fromJson(userJson(role: 'pharmacy')).canDonate, isFalse);
    expect(UserRole.fromJson('unknown'), UserRole.individual);
  });

  test('ResourceDonation parses nested donor and distance', () {
    final donation = ResourceDonation.fromJson({
      'id': 7,
      'donor': {'id': 2, 'display_name': 'خالد', 'role': 'individual', 'is_verified': true},
      'category': 1,
      'category_name': 'ملابس',
      'title': 'معطف شتوي',
      'quantity': 2,
      'condition': 'new',
      'location': {'lat': 33.5, 'lng': 36.3},
      'status': 'available',
      'status_display': 'متاح',
      'distance_km': 1.25,
      'reserved_by': null,
    });
    expect(donation.donor.displayName, 'خالد');
    expect(donation.condition, ItemCondition.newItem);
    expect(donation.isAvailable, isTrue);
    expect(donation.distanceKm, 1.25);
  });

  test('MedicationDonation computes days to expiry', () {
    final donation = MedicationDonation.fromJson({
      'id': 1,
      'donor': {'id': 2, 'display_name': 'خالد', 'role': 'individual'},
      'pharmacy_detail': {'id': 3, 'display_name': 'صيدلية الشفاء'},
      'medication_name': 'Panadol',
      'form': 'tablet',
      'quantity': 10,
      'quantity_remaining': 4,
      'expiry_date': '2027-01-31',
      'status': 'approved',
    });
    expect(donation.pharmacy.name, 'صيدلية الشفاء');
    expect(donation.daysToExpiry(DateTime(2027, 1, 1, 15)), 30);
  });

  test('earliest accepted expiry is 30 days from today', () {
    expect(earliestAcceptedExpiry(DateTime(2026, 12, 13, 18)), DateTime(2027, 1, 12));
  });

  test('MedicationRequest outstanding quantity', () {
    final request = MedicationRequest.fromJson({
      'id': 5,
      'requester': {'id': 2, 'display_name': 'علي', 'role': 'individual'},
      'pharmacy_detail': {'id': 3, 'display_name': 'صيدلية'},
      'medication_name': 'Insulin',
      'quantity': 5,
      'quantity_fulfilled': 2,
      'urgency': 'high',
      'status': 'approved',
    });
    expect(request.quantityOutstanding, 3);
    expect(request.urgency, Urgency.high);
  });

  test('notifications deep-link to the right screen', () {
    AppNotification n(Map<String, dynamic> data) =>
        AppNotification(id: 1, kind: 'system', title: '', body: '', data: data, isRead: false);
    expect(notificationRoute(n({'conversation_id': 4})), '/chats/4');
    expect(notificationRoute(n({'medication_request_id': 9})), '/medications/requests/9');
    expect(notificationRoute(n({'resource_donation_id': 2})), '/resources/donations/2');
    expect(notificationRoute(n({})), isNull);
  });
}
