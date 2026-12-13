import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:musharaka/core/network/api_exception.dart';
import 'package:musharaka/core/storage/token_storage.dart';
import 'package:musharaka/features/auth/data/auth_repository.dart';

import '../helpers/fake_http.dart';

void main() {
  late InMemoryTokenStorage storage;

  AuthRepository build(Map<String, Handler> routes) {
    final dio = Dio(BaseOptions(baseUrl: 'http://api.test/api/'))..httpClientAdapter = FakeAdapter(routes);
    return AuthRepository(dio, storage);
  }

  setUp(() => storage = InMemoryTokenStorage());

  test('login saves both tokens and returns the user', () async {
    final repo = build({
      'POST auth/login/': (o) {
        expect((o.data as Map)['email'], 'user@musharaka.test');
        return (status: 200, body: {'access': 'A', 'refresh': 'R', 'user': userJson()});
      },
    });
    final user = await repo.login('  user@musharaka.test ', 'secret123');
    expect(user.displayName, 'سارة أحمد');
    expect(await storage.readAccess(), 'A');
    expect(await storage.readRefresh(), 'R');
  });

  test('login error is mapped to an ApiException with the server message', () async {
    final repo = build({
      'POST auth/login/': (_) => (status: 401, body: {'detail': 'البريد الإلكتروني أو كلمة المرور غير صحيحة.'}),
    });
    await expectLater(
      repo.login('x@y.z', 'bad'),
      throwsA(isA<ApiException>().having((e) => e.message, 'message', contains('غير صحيحة'))),
    );
  });

  test('restoreSession returns null without a token', () async {
    expect(await build({}).restoreSession(), isNull);
  });

  test('restoreSession drops an invalid token', () async {
    await storage.save(access: 'A');
    final repo = build({'GET auth/me/': (_) => (status: 401, body: {'detail': 'invalid'})});
    expect(await repo.restoreSession(), isNull);
    expect(await storage.readAccess(), isNull);
  });
}
