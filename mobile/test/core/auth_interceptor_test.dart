import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:musharaka/core/network/auth_interceptor.dart';
import 'package:musharaka/core/storage/token_storage.dart';

import '../helpers/fake_http.dart';

void main() {
  late InMemoryTokenStorage storage;
  late int expiredCalls;

  Dio buildDio(FakeAdapter adapter) {
    final dio = Dio(BaseOptions(baseUrl: 'http://api.test/api/'))..httpClientAdapter = adapter;
    dio.interceptors.add(AuthInterceptor(dio: dio, storage: storage, onSessionExpired: () => expiredCalls++));
    return dio;
  }

  setUp(() {
    storage = InMemoryTokenStorage();
    expiredCalls = 0;
  });

  test('attaches the bearer token to private requests only', () async {
    await storage.save(access: 'A1', refresh: 'R1');
    final adapter = FakeAdapter({
      'GET auth/me/': (_) => (status: 200, body: userJson()),
      'POST auth/login/': (_) => (status: 200, body: {}),
    });
    final dio = buildDio(adapter);
    await dio.get<void>('auth/me/');
    await dio.post<void>('auth/login/');
    expect(adapter.requests[0].headers['Authorization'], 'Bearer A1');
    expect(adapter.requests[1].headers.containsKey('Authorization'), isFalse);
  });

  test('refreshes once on 401 and retries with the new token', () async {
    await storage.save(access: 'old', refresh: 'R1');
    final adapter = FakeAdapter({
      'GET auth/me/': (o) => o.headers['Authorization'] == 'Bearer new'
          ? (status: 200, body: userJson())
          : (status: 401, body: {'detail': 'expired'}),
      'POST auth/refresh/': (_) => (status: 200, body: {'access': 'new', 'refresh': 'R2'}),
    });
    final response = await buildDio(adapter).get<Map<String, dynamic>>('auth/me/');
    expect(response.data!['id'], 1);
    expect(await storage.readAccess(), 'new');
    expect(await storage.readRefresh(), 'R2');
    expect(expiredCalls, 0);
  });

  test('clears the session when the refresh token is rejected', () async {
    await storage.save(access: 'old', refresh: 'bad');
    final adapter = FakeAdapter({
      'GET auth/me/': (_) => (status: 401, body: {'detail': 'expired'}),
      'POST auth/refresh/': (_) => (status: 401, body: {'detail': 'invalid'}),
    });
    await expectLater(buildDio(adapter).get<void>('auth/me/'), throwsA(isA<DioException>()));
    expect(await storage.readAccess(), isNull);
    expect(expiredCalls, 1);
  });
}
