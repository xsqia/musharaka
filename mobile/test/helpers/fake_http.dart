import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';

typedef Handler = ({int status, Object? body}) Function(RequestOptions options);

/// Routes requests to canned responses: `'POST auth/login/'` -> handler.
class FakeAdapter implements HttpClientAdapter {
  FakeAdapter(this.routes);

  final Map<String, Handler> routes;
  final List<RequestOptions> requests = [];

  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? requestStream, Future<void>? cancelFuture) async {
    requests.add(options);
    final key = '${options.method} ${options.path}';
    final handler = routes[key];
    if (handler == null) return ResponseBody.fromString('{"detail":"not found"}', 404, headers: _json);
    final result = handler(options);
    return ResponseBody.fromString(jsonEncode(result.body), result.status, headers: _json);
  }

  static final _json = {
    Headers.contentTypeHeader: [Headers.jsonContentType],
  };

  @override
  void close({bool force = false}) {}
}

Map<String, dynamic> userJson({int id = 1, String role = 'individual', bool verified = true}) => {
      'id': id,
      'email': 'user$id@musharaka.test',
      'first_name': 'سارة',
      'last_name': 'أحمد',
      'display_name': 'سارة أحمد',
      'role': role,
      'phone': '',
      'address': 'دمشق',
      'location': {'lat': 33.51, 'lng': 36.27},
      'avatar': null,
      'is_verified': verified,
      'verification_note': '',
      'is_active': true,
      'date_joined': '2026-12-01T10:00:00Z',
    };
