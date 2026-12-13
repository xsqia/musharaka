import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/location/location_service.dart';
import '../data/medication_models.dart';
import '../data/medication_repository.dart';

final nearbyPharmaciesProvider = FutureProvider.autoDispose<List<Pharmacy>>((ref) async {
  final center = await ref.watch(currentLocationProvider.future);
  final repository = ref.watch(medicationRepositoryProvider);
  final nearby = await repository.pharmacies(near: center, radiusKm: 25);
  // Fall back to every verified pharmacy when none is close by.
  return nearby.isNotEmpty ? nearby : repository.pharmacies();
});

/// Donations visible to the current user, optionally filtered by status.
final medicationDonationsProvider = FutureProvider.autoDispose.family<List<MedicationDonation>, String?>(
  (ref, status) => ref.watch(medicationRepositoryProvider).donations(status: status),
);

final medicationRequestsProvider = FutureProvider.autoDispose.family<List<MedicationRequest>, String?>(
  (ref, status) => ref.watch(medicationRepositoryProvider).requests(status: status),
);

final medicationDonationProvider = FutureProvider.autoDispose.family<MedicationDonation, int>(
  (ref, id) => ref.watch(medicationRepositoryProvider).donation(id),
);

final medicationRequestProvider = FutureProvider.autoDispose.family<MedicationRequest, int>(
  (ref, id) => ref.watch(medicationRepositoryProvider).request(id),
);

final medicationMatchesProvider = FutureProvider.autoDispose.family<List<MedicationDonation>, int>(
  (ref, requestId) => ref.watch(medicationRepositoryProvider).matches(requestId),
);

final distributionsProvider = FutureProvider.autoDispose<List<Distribution>>(
  (ref) => ref.watch(medicationRepositoryProvider).distributions(),
);

final pharmacyStatsProvider = FutureProvider.autoDispose<PharmacyStats>(
  (ref) => ref.watch(medicationRepositoryProvider).pharmacyStats(),
);

void invalidateMedications(void Function(ProviderOrFamily provider) invalidate) {
  for (final provider in <ProviderOrFamily>[
    medicationDonationsProvider,
    medicationRequestsProvider,
    medicationDonationProvider,
    medicationRequestProvider,
    medicationMatchesProvider,
    distributionsProvider,
    pharmacyStatsProvider,
  ]) {
    invalidate(provider);
  }
}
