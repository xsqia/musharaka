import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/config/env.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/async_value_view.dart';
import '../../../core/widgets/feedback.dart';
import '../../../core/widgets/status_chip.dart';
import '../../auth/data/app_user.dart';
import '../../medications/presentation/pharmacy_dashboard_screen.dart' show StatTile;
import '../../resources/application/resource_providers.dart';
import '../../resources/data/resource_repository.dart';
import '../../resources/presentation/resource_cards.dart';
import '../application/admin_providers.dart';
import '../data/admin_repository.dart';

class AdminDashboardScreen extends ConsumerWidget {
  const AdminDashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final stats = ref.watch(adminStatsProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('لوحة الإدارة')),
      body: RefreshIndicator(
        onRefresh: () => ref.refresh(adminStatsProvider.future),
        child: ListView(
          padding: const EdgeInsets.all(12),
          children: [
            AsyncValueView(
              value: stats,
              onRetry: () => ref.invalidate(adminStatsProvider),
              data: (s) => GridView.count(
                crossAxisCount: 2,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                childAspectRatio: 2.4,
                mainAxisSpacing: 8,
                crossAxisSpacing: 8,
                children: [
                  StatTile(label: 'المستخدمون', value: '${s.totalUsers}', icon: Icons.people),
                  StatTile(
                    label: 'بانتظار التوثيق',
                    value: '${s.pendingVerifications}',
                    icon: Icons.verified_user,
                    color: AppColors.warning,
                  ),
                  StatTile(
                    label: 'تبرعات موارد متاحة',
                    value: '${s.resourceDonations['available'] ?? 0}',
                    icon: Icons.inventory_2,
                  ),
                  StatTile(
                    label: 'أدوية معتمدة',
                    value: '${s.medicationDonations['approved'] ?? 0}',
                    icon: Icons.medication,
                  ),
                  StatTile(
                    label: 'طلبات أدوية مفتوحة',
                    value: '${(s.medicationRequests['pending'] ?? 0) + (s.medicationRequests['approved'] ?? 0)}',
                    icon: Icons.healing,
                    color: AppColors.info,
                  ),
                  StatTile(label: 'عمليات صرف', value: '${s.distributions}', icon: Icons.volunteer_activism),
                ],
              ),
            ),
            const SizedBox(height: 12),
            for (final (icon, title, route) in [
              (Icons.verified_user_outlined, 'توثيق الصيدليات والجمعيات', '/admin/verifications'),
              (Icons.fact_check_outlined, 'مراجعة التبرعات الحساسة', '/admin/reviews'),
              (Icons.manage_accounts_outlined, 'إدارة المستخدمين', '/admin/users'),
              (Icons.history, 'سجل العمليات', '/admin/audit'),
            ])
              Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  leading: Icon(icon, color: AppColors.primary),
                  title: Text(title),
                  trailing: const Icon(Icons.chevron_left),
                  onTap: () => context.push(route),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class VerificationsScreen extends ConsumerWidget {
  const VerificationsScreen({super.key});

  Future<void> _verify(BuildContext context, WidgetRef ref, AppUser user, bool approve) async {
    var note = '';
    if (!approve) {
      final reason = await promptText(context, title: 'سبب الرفض');
      if (reason == null) return;
      note = reason;
    }
    try {
      await ref.read(adminRepositoryProvider).verify(user.id, approve: approve, note: note);
      ref
        ..invalidate(pendingVerificationsProvider)
        ..invalidate(adminStatsProvider);
      if (context.mounted) showMessage(context, approve ? 'تم توثيق الحساب.' : 'تم رفض التوثيق.');
    } catch (error) {
      if (context.mounted) showMessage(context, error.toString(), error: true);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pending = ref.watch(pendingVerificationsProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('طلبات التوثيق')),
      body: AsyncValueView(
        value: pending,
        onRetry: () => ref.invalidate(pendingVerificationsProvider),
        data: (users) => users.isEmpty
            ? const EmptyState(icon: Icons.task_alt, message: 'لا توجد طلبات توثيق معلّقة.')
            : ListView(
                padding: const EdgeInsets.all(12),
                children: [
                  for (final u in users)
                    Card(
                      margin: const EdgeInsets.only(bottom: 8),
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(u.displayName, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                            Text('${u.role.label} • ${u.email}'),
                            if (u.licenseNumber != null) Text('رقم الترخيص: ${u.licenseNumber}'),
                            if (u.address.isNotEmpty) Text('العنوان: ${u.address}'),
                            if (u.verificationNote.isNotEmpty)
                              Text('ملاحظة سابقة: ${u.verificationNote}', style: const TextStyle(color: Colors.red)),
                            Text('سجّل ${formatDate(u.dateJoined)}', style: const TextStyle(color: Colors.black54)),
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                Expanded(
                                  child: FilledButton(
                                    onPressed: () => _verify(context, ref, u, true),
                                    child: const Text('توثيق'),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: OutlinedButton(
                                    style: OutlinedButton.styleFrom(foregroundColor: Colors.red),
                                    onPressed: () => _verify(context, ref, u, false),
                                    child: const Text('رفض'),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
      ),
    );
  }
}

class ResourceReviewsScreen extends ConsumerWidget {
  const ResourceReviewsScreen({super.key});

  Future<void> _review(BuildContext context, WidgetRef ref, int id, bool approve) async {
    var note = '';
    if (!approve) {
      final reason = await promptText(context, title: 'سبب الرفض');
      if (reason == null) return;
      note = reason;
    }
    try {
      await ref.read(resourceRepositoryProvider).reviewDonation(id, approve: approve, note: note);
      invalidateResources(ref.invalidate);
      if (context.mounted) showMessage(context, approve ? 'تم نشر التبرع.' : 'تم رفض التبرع.');
    } catch (error) {
      if (context.mounted) showMessage(context, error.toString(), error: true);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pending = ref.watch(pendingResourceReviewsProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('مراجعة التبرعات')),
      body: AsyncValueView(
        value: pending,
        onRetry: () => ref.invalidate(pendingResourceReviewsProvider),
        data: (items) => items.isEmpty
            ? const EmptyState(icon: Icons.task_alt, message: 'لا توجد تبرعات بانتظار المراجعة.')
            : ListView(
                padding: const EdgeInsets.all(12),
                children: [
                  for (final d in items) ...[
                    DonationCard(donation: d, showStatus: true),
                    Row(
                      children: [
                        TextButton.icon(
                          onPressed: () => _review(context, ref, d.id, true),
                          icon: const Icon(Icons.check),
                          label: const Text('قبول ونشر'),
                        ),
                        TextButton.icon(
                          style: TextButton.styleFrom(foregroundColor: Colors.red),
                          onPressed: () => _review(context, ref, d.id, false),
                          icon: const Icon(Icons.close),
                          label: const Text('رفض'),
                        ),
                      ],
                    ),
                    const Divider(),
                  ],
                ],
              ),
      ),
    );
  }
}

class UsersAdminScreen extends ConsumerStatefulWidget {
  const UsersAdminScreen({super.key});

  @override
  ConsumerState<UsersAdminScreen> createState() => _UsersAdminScreenState();
}

class _UsersAdminScreenState extends ConsumerState<UsersAdminScreen> {
  UserQuery _query = const UserQuery();

  Future<void> _toggle(AppUser user) async {
    final suspend = user.isActive;
    if (!await confirm(context, suspend ? 'إيقاف حساب ${user.displayName}؟' : 'إعادة تفعيل الحساب؟')) return;
    try {
      await ref.read(adminRepositoryProvider).setActive(user.id, !suspend);
      ref.invalidate(adminUsersProvider(_query));
    } catch (error) {
      if (mounted) showMessage(context, error.toString(), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final users = ref.watch(adminUsersProvider(_query));
    return Scaffold(
      appBar: AppBar(title: const Text('المستخدمون')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: TextField(
              decoration: const InputDecoration(hintText: 'بحث بالاسم أو البريد', prefixIcon: Icon(Icons.search), isDense: true),
              onSubmitted: (v) => setState(() => _query = UserQuery(role: _query.role, search: v.trim())),
            ),
          ),
          SizedBox(
            height: 44,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              children: [
                for (final role in [null, ...UserRole.values])
                  Padding(
                    padding: const EdgeInsetsDirectional.only(end: 6),
                    child: ChoiceChip(
                      label: Text(role?.label ?? 'الكل'),
                      selected: _query.role == role?.name,
                      onSelected: (_) => setState(() => _query = UserQuery(role: role?.name, search: _query.search)),
                    ),
                  ),
              ],
            ),
          ),
          Expanded(
            child: AsyncValueView(
              value: users,
              onRetry: () => ref.invalidate(adminUsersProvider(_query)),
              data: (list) => list.isEmpty
                  ? const EmptyState(icon: Icons.person_search, message: 'لا يوجد مستخدمون مطابقون.')
                  : ListView.separated(
                      itemCount: list.length,
                      separatorBuilder: (_, _) => const Divider(height: 1),
                      itemBuilder: (_, i) {
                        final u = list[i];
                        return ListTile(
                          leading: CircleAvatar(
                            backgroundImage: u.avatar == null ? null : NetworkImage(Env.mediaUrl(u.avatar)!),
                            child: u.avatar == null ? const Icon(Icons.person) : null,
                          ),
                          title: Text(u.displayName),
                          subtitle: Text('${u.role.label} • ${u.email}'),
                          trailing: Wrap(
                            spacing: 4,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              if (!u.isActive) const StatusChip(status: 'cancelled', label: 'موقوف'),
                              if (u.isVerified) const Icon(Icons.verified, color: AppColors.primary, size: 18),
                              if (!u.isAdmin)
                                IconButton(
                                  tooltip: u.isActive ? 'إيقاف' : 'تفعيل',
                                  onPressed: () => _toggle(u),
                                  icon: Icon(u.isActive ? Icons.block : Icons.lock_open),
                                ),
                            ],
                          ),
                        );
                      },
                    ),
            ),
          ),
        ],
      ),
    );
  }
}

class AuditLogScreen extends ConsumerWidget {
  const AuditLogScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final log = ref.watch(auditLogProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('سجل العمليات')),
      body: AsyncValueView(
        value: log,
        onRetry: () => ref.invalidate(auditLogProvider),
        data: (entries) => entries.isEmpty
            ? const EmptyState(icon: Icons.history, message: 'السجل فارغ.')
            : ListView.separated(
                itemCount: entries.length,
                separatorBuilder: (_, _) => const Divider(height: 1),
                itemBuilder: (_, i) {
                  final e = entries[i];
                  return ListTile(
                    dense: true,
                    leading: const Icon(Icons.bolt),
                    title: Text(e.action, textDirection: TextDirection.ltr),
                    subtitle: Text('${e.actor ?? 'النظام'} • ${e.target}'),
                    trailing: Text(formatDateTime(e.createdAt), style: const TextStyle(fontSize: 11)),
                  );
                },
              ),
      ),
    );
  }
}
