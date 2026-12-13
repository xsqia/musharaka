import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/data/app_user.dart';
import '../data/admin_repository.dart';

final adminStatsProvider = FutureProvider.autoDispose<AdminStats>((ref) => ref.watch(adminRepositoryProvider).stats());

final adminUsersProvider = FutureProvider.autoDispose.family<List<AppUser>, UserQuery>(
  (ref, query) => ref.watch(adminRepositoryProvider).users(query),
);

/// Pharmacies and charities waiting for verification.
final pendingVerificationsProvider = FutureProvider.autoDispose<List<AppUser>>((ref) async {
  final users = await ref.watch(adminRepositoryProvider).users(const UserQuery(verified: false));
  return users.where((u) => u.role == UserRole.pharmacy || u.role == UserRole.organization).toList();
});

final auditLogProvider = FutureProvider.autoDispose<List<AuditEntry>>(
  (ref) => ref.watch(adminRepositoryProvider).auditLog(),
);
