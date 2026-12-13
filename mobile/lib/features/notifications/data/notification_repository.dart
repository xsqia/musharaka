import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/network/paginated.dart';
import '../../../core/utils/json.dart';

class AppNotification {
  const AppNotification({
    required this.id,
    required this.kind,
    required this.title,
    required this.body,
    required this.data,
    required this.isRead,
    this.createdAt,
  });

  final int id;
  final String kind;
  final String title;
  final String body;
  final Map<String, dynamic> data;
  final bool isRead;
  final DateTime? createdAt;

  AppNotification markedRead() =>
      AppNotification(id: id, kind: kind, title: title, body: body, data: data, isRead: true, createdAt: createdAt);

  factory AppNotification.fromJson(JsonMap json) => AppNotification(
        id: json['id'] as int,
        kind: json['kind'] as String? ?? 'system',
        title: json['title'] as String? ?? '',
        body: json['body'] as String? ?? '',
        data: (json['data'] as Map?)?.cast<String, dynamic>() ?? const {},
        isRead: json['is_read'] as bool? ?? false,
        createdAt: dateFromJson(json['created_at']),
      );
}

class NotificationRepository {
  NotificationRepository(this._dio);

  final Dio _dio;

  Future<List<AppNotification>> list() => guardApi(() async {
        final response = await _dio.get<Object>('notifications/', queryParameters: {'page_size': 50});
        return Paginated.fromJson(response.data, AppNotification.fromJson).results;
      });

  Future<void> markRead(int id) => guardApi(() => _dio.post<void>('notifications/$id/read/'));

  Future<void> markAllRead() => guardApi(() => _dio.post<void>('notifications/read-all/'));
}

final notificationRepositoryProvider = Provider<NotificationRepository>(
  (ref) => NotificationRepository(ref.watch(dioProvider)),
);
