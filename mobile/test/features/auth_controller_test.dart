import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:musharaka/core/network/api_client.dart';
import 'package:musharaka/core/network/api_exception.dart';
import 'package:musharaka/core/router/app_router.dart';
import 'package:musharaka/features/auth/application/auth_controller.dart';
import 'package:musharaka/features/auth/data/app_user.dart';
import 'package:musharaka/features/auth/data/auth_repository.dart';

import '../helpers/fake_http.dart';

class MockAuthRepository extends Mock implements AuthRepository {}

void main() {
  late MockAuthRepository repository;
  late ProviderContainer container;
  final user = AppUser.fromJson(userJson());

  setUp(() {
    repository = MockAuthRepository();
    container = ProviderContainer(overrides: [authRepositoryProvider.overrideWithValue(repository)]);
    addTearDown(container.dispose);
  });

  test('restores a saved session on start', () async {
    when(() => repository.restoreSession()).thenAnswer((_) async => user);
    expect(await container.read(authControllerProvider.future), isNotNull);
    expect(container.read(currentUserProvider)!.email, user.email);
  });

  test('signIn stores the user; signOut clears it', () async {
    when(() => repository.restoreSession()).thenAnswer((_) async => null);
    when(() => repository.login(any(), any())).thenAnswer((_) async => user);
    when(() => repository.logout()).thenAnswer((_) async {});
    await container.read(authControllerProvider.future);

    await container.read(authControllerProvider.notifier).signIn('a@b.co', 'pw');
    expect(container.read(currentUserProvider), isNotNull);

    await container.read(authControllerProvider.notifier).signOut();
    expect(container.read(currentUserProvider), isNull);
    verify(() => repository.logout()).called(1);
  });

  test('failed sign-in surfaces through SubmitController', () async {
    when(() => repository.restoreSession()).thenAnswer((_) async => null);
    when(() => repository.login(any(), any())).thenThrow(ApiException('بيانات الدخول غير صحيحة.'));
    await container.read(authControllerProvider.future);
    final sub = container.listen(submitControllerProvider('login'), (_, _) {});
    addTearDown(sub.close);

    final ok = await container
        .read(submitControllerProvider('login').notifier)
        .run(() => container.read(authControllerProvider.notifier).signIn('a@b.co', 'bad'));
    expect(ok, isFalse);
    expect(container.read(submitControllerProvider('login')).error.toString(), 'بيانات الدخول غير صحيحة.');
    expect(container.read(currentUserProvider), isNull);
  });

  test('session expiry signs the user out', () async {
    when(() => repository.restoreSession()).thenAnswer((_) async => user);
    await container.read(authControllerProvider.future);
    container.read(sessionExpiredProvider.notifier).state++;
    expect(container.read(currentUserProvider), isNull);
  });

  group('authRedirect', () {
    const loading = AsyncLoading<AppUser?>();
    const signedOut = AsyncData<AppUser?>(null);
    final signedIn = AsyncData<AppUser?>(user);
    final pharmacy = AsyncData<AppUser?>(AppUser.fromJson(userJson(role: 'pharmacy')));

    test('waits on splash while the session loads', () {
      expect(authRedirect(auth: loading, location: '/home'), '/splash');
      expect(authRedirect(auth: loading, location: '/splash'), isNull);
    });

    test('guards private routes', () {
      expect(authRedirect(auth: signedOut, location: '/home'), '/login');
      expect(authRedirect(auth: signedOut, location: '/register'), isNull);
      expect(authRedirect(auth: signedIn, location: '/login'), '/home');
      expect(authRedirect(auth: signedIn, location: '/explore'), isNull);
    });

    test('enforces roles', () {
      expect(authRedirect(auth: signedIn, location: '/admin/users'), '/home');
      expect(authRedirect(auth: pharmacy, location: '/medications/donate'), '/home');
      expect(authRedirect(auth: signedIn, location: '/medications/donate'), isNull);
    });
  });
}
