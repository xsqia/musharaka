import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:latlong2/latlong.dart';

import '../../../core/network/api_client.dart';
import '../data/app_user.dart';
import '../data/auth_repository.dart';

/// Global session state: `null` means signed out.
class AuthController extends AsyncNotifier<AppUser?> {
  AuthRepository get _repository => ref.read(authRepositoryProvider);

  @override
  Future<AppUser?> build() async {
    ref.listen(sessionExpiredProvider, (_, _) => state = const AsyncData(null));
    return _repository.restoreSession();
  }

  Future<void> signIn(String email, String password) async {
    final user = await _repository.login(email, password);
    state = AsyncData(user);
  }

  Future<void> register(RegistrationData data) async {
    await _repository.register(data);
    await signIn(data.email, data.password);
  }

  Future<void> refreshUser() async {
    state = AsyncData(await _repository.me());
  }

  Future<void> updateProfile({
    String? firstName,
    String? lastName,
    String? phone,
    String? address,
    LatLng? location,
    String? workingHours,
    XFile? avatar,
  }) async {
    final user = await _repository.updateProfile(
      firstName: firstName,
      lastName: lastName,
      phone: phone,
      address: address,
      location: location,
      workingHours: workingHours,
      avatar: avatar,
    );
    state = AsyncData(user);
  }

  Future<void> signOut() async {
    await _repository.logout();
    state = const AsyncData(null);
  }
}

final authControllerProvider = AsyncNotifierProvider<AuthController, AppUser?>(AuthController.new);

/// Convenience accessor for screens that are only reachable when signed in.
final currentUserProvider = Provider<AppUser?>((ref) => ref.watch(authControllerProvider).valueOrNull);

/// Tracks a one-off form submission (login, register, save...) for loading and error UI.
/// The family key names the form, e.g. `ref.watch(submitControllerProvider('login'))`.
class SubmitController extends AutoDisposeFamilyNotifier<AsyncValue<void>, String> {
  @override
  AsyncValue<void> build(String form) => const AsyncData(null);

  /// Returns `true` when [action] succeeded.
  Future<bool> run(Future<void> Function() action) async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(action);
    return !state.hasError;
  }
}

final submitControllerProvider =
    AutoDisposeNotifierProvider.family<SubmitController, AsyncValue<void>, String>(
  SubmitController.new,
);
