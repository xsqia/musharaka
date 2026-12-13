import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/network/paginated.dart';
import '../../../core/utils/json.dart';
import '../../auth/data/app_user.dart';

class AdminStats {
  const AdminStats({
    required this.usersByRole,
    required this.pendingVerifications,
    required this.resourceDonations,
    required this.medicationDonations,
    required this.medicationRequests,
    required this.distributions,
  });

  final Map<String, int> usersByRole;
  final int pendingVerifications;
  final Map<String, int> resourceDonations;
  final Map<String, int> medicationDonations;
  final Map<String, int> medicationRequests;
  final int distributions;

  int get totalUsers => usersByRole.values.fold(0, (a, b) => a + b);

  static Map<String, int> _counts(Object? json) =>
      (json as Map?)?.map((k, v) => MapEntry(k.toString(), (v as num).toInt())) ?? const {};

  factory AdminStats.fromJson(JsonMap json) => AdminStats(
        usersByRole: _counts(json['users']),
        pendingVerifications: json['pending_verifications'] as int? ?? 0,
        resourceDonations: _counts(json['resource_donations']),
        medicationDonations: _counts(json['medication_donations']),
        medicationRequests: _counts(json['medication_requests']),
        distributions: json['distributions'] as int? ?? 0,
      );
}

class AuditEntry {
  const AuditEntry({required this.id, required this.action, required this.target, this.actor, this.createdAt});

  final int id;
  final String action;
  final String target;
  final String? actor;
  final DateTime? createdAt;

  factory AuditEntry.fromJson(JsonMap json) => AuditEntry(
        id: json['id'] as int,
        action: json['action'] as String,
        target: '${json['target_type']} #${json['target_id']}',
        actor: json['actor_email'] as String?,
        createdAt: dateFromJson(json['created_at']),
      );
}

class UserQuery {
  const UserQuery({this.role, this.verified, this.search = ''});

  final String? role;
  final bool? verified;
  final String search;

  @override
  bool operator ==(Object other) =>
      other is UserQuery && other.role == role && other.verified == verified && other.search == search;

  @override
  int get hashCode => Object.hash(role, verified, search);
}

class AdminRepository {
  AdminRepository(this._dio);

  final Dio _dio;

  Future<AdminStats> stats() => guardApi(() async {
        final response = await _dio.get<JsonMap>('admin/stats/');
        return AdminStats.fromJson(response.data!);
      });

  Future<List<AppUser>> users(UserQuery query) => guardApi(() async {
        final response = await _dio.get<Object>('admin/users/', queryParameters: {
          'page_size': 100,
          'role': ?query.role,
          'is_verified': ?query.verified,
          if (query.search.isNotEmpty) 'search': query.search,
        });
        return Paginated.fromJson(response.data, AppUser.fromJson).results;
      });

  Future<AppUser> verify(int userId, {required bool approve, String note = ''}) => guardApi(() async {
        final response = await _dio.post<JsonMap>(
          'admin/users/$userId/verify/',
          data: {'approve': approve, 'note': note},
        );
        return AppUser.fromJson(response.data!);
      });

  Future<AppUser> setActive(int userId, bool active) => guardApi(() async {
        final response = await _dio.post<JsonMap>('admin/users/$userId/${active ? 'activate' : 'suspend'}/');
        return AppUser.fromJson(response.data!);
      });

  Future<List<AuditEntry>> auditLog() => guardApi(() async {
        final response = await _dio.get<Object>('admin/audit-logs/', queryParameters: {'page_size': 100});
        return Paginated.fromJson(response.data, AuditEntry.fromJson).results;
      });
}

final adminRepositoryProvider = Provider<AdminRepository>((ref) => AdminRepository(ref.watch(dioProvider)));
