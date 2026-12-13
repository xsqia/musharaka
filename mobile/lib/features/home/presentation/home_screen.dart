import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/async_value_view.dart';
import '../../../core/widgets/feedback.dart';
import '../../admin/presentation/admin_screens.dart';
import '../../auth/application/auth_controller.dart';
import '../../auth/data/app_user.dart';
import '../../medications/presentation/pharmacy_dashboard_screen.dart';
import '../../resources/application/resource_providers.dart';
import '../../resources/presentation/resource_cards.dart';

/// First tab: a role-specific dashboard.
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(currentUserProvider)!;
    return switch (user.role) {
      UserRole.admin => const AdminDashboardScreen(),
      UserRole.pharmacy => const PharmacyDashboardScreen(),
      _ => const _DonorHome(),
    };
  }
}

class _DonorHome extends ConsumerWidget {
  const _DonorHome();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(currentUserProvider)!;
    final nearby = ref.watch(nearbyDonationsProvider);
    final pendingOrg = user.role == UserRole.organization && !user.isVerified;
    final actions = [
      (Icons.card_giftcard, 'تبرع بمورد', '/resources/donations/new'),
      (Icons.medication, 'تبرع بدواء', '/medications/donate'),
      (Icons.front_hand, 'اطلب مساعدة', '/resources/requests/new'),
      (Icons.healing, 'اطلب دواء', '/medications/request'),
    ];
    return Scaffold(
      appBar: AppBar(title: const Text('مشاركة')),
      body: RefreshIndicator(
        onRefresh: () => ref.refresh(nearbyDonationsProvider.future),
        child: ListView(
          children: [
            Container(
              margin: const EdgeInsets.all(12),
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                gradient: const LinearGradient(colors: [AppColors.primary, AppColors.primaryLight]),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('أهلاً ${user.firstName.isEmpty ? user.displayName : user.firstName} 👋',
                      style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 4),
                  const Text('ما لا تحتاجه قد يكون كل ما يحتاجه غيرك.', style: TextStyle(color: Colors.white)),
                ],
              ),
            ),
            if (pendingOrg)
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 12),
                child: Card(
                  child: ListTile(
                    leading: Icon(Icons.hourglass_top, color: AppColors.warning),
                    title: Text('حساب الجمعية قيد التوثيق'),
                    subtitle: Text('ستتمكن من التبرع والطلب بعد موافقة الإدارة.'),
                  ),
                ),
              ),
            if (user.canDonate)
              GridView.count(
                crossAxisCount: 2,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                padding: const EdgeInsets.symmetric(horizontal: 12),
                mainAxisSpacing: 8,
                crossAxisSpacing: 8,
                childAspectRatio: 2.2,
                children: [
                  for (final (icon, label, route) in actions)
                    Card(
                      child: InkWell(
                        borderRadius: BorderRadius.circular(14),
                        onTap: () => context.push(route),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(icon, color: AppColors.primary),
                            const SizedBox(width: 8),
                            Text(label, style: const TextStyle(fontWeight: FontWeight.w600)),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            SectionTitle(
              'تبرعات قريبة منك',
              trailing: TextButton(onPressed: () => context.go('/explore'), child: const Text('عرض الكل')),
            ),
            AsyncValueView(
              value: nearby,
              onRetry: () => ref.invalidate(nearbyDonationsProvider),
              data: (items) => items.isEmpty
                  ? const EmptyState(icon: Icons.search_off, message: 'لا توجد تبرعات قريبة الآن.')
                  : Column(
                      children: [
                        for (final d in items.take(5))
                          Padding(
                            padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
                            child: DonationCard(donation: d),
                          ),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
