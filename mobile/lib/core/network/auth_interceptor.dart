import 'package:dio/dio.dart';

import '../storage/token_storage.dart';

/// Adds the bearer token and transparently refreshes it once on a 401.
class AuthInterceptor extends QueuedInterceptor {
  AuthInterceptor({required this.dio, required this.storage, required this.onSessionExpired});

  final Dio dio;
  final TokenStorage storage;
  final void Function() onSessionExpired;

  static const _publicPaths = ['auth/login/', 'auth/register/', 'auth/refresh/'];
  static const _retriedKey = 'auth_retried';

  bool _isPublic(RequestOptions options) => _publicPaths.any(options.path.endsWith);

  @override
  Future<void> onRequest(RequestOptions options, RequestInterceptorHandler handler) async {
    if (!_isPublic(options)) {
      final token = await storage.readAccess();
      if (token != null) options.headers['Authorization'] = 'Bearer $token';
    }
    handler.next(options);
  }

  @override
  Future<void> onError(DioException err, ErrorInterceptorHandler handler) async {
    final options = err.requestOptions;
    final unauthorized = err.response?.statusCode == 401;
    if (!unauthorized || _isPublic(options) || options.extra[_retriedKey] == true) {
      return handler.next(err);
    }
    final refresh = await storage.readRefresh();
    if (refresh == null) {
      onSessionExpired();
      return handler.next(err);
    }
    try {
      // A separate client so the refresh call skips this interceptor; same transport.
      final refreshDio = Dio(BaseOptions(baseUrl: dio.options.baseUrl))..httpClientAdapter = dio.httpClientAdapter;
      final response = await refreshDio.post<Map<String, dynamic>>(
        'auth/refresh/',
        data: {'refresh': refresh},
      );
      final data = response.data!;
      await storage.save(access: data['access'] as String, refresh: data['refresh'] as String?);
      options.extra[_retriedKey] = true;
      options.headers['Authorization'] = 'Bearer ${data['access']}';
      handler.resolve(await dio.fetch(options));
    } on DioException {
      await storage.clear();
      onSessionExpired();
      handler.next(err);
    }
  }
}
