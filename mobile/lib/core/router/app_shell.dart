import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/chat/application/chat_controllers.dart';
import '../../features/notifications/application/notifications_controller.dart';

/// Bottom navigation around the five main tabs.
class AppShell extends ConsumerWidget {
  const AppShell({super.key, required this.shell});

  final StatefulNavigationShell shell;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final unreadNotifications = ref.watch(unreadNotificationsProvider);
    final unreadChats = ref.watch(unreadChatsProvider);
    Widget badge(IconData icon, int count) =>
        Badge(isLabelVisible: count > 0, label: Text('$count'), child: Icon(icon));
    return Scaffold(
      body: shell,
      bottomNavigationBar: NavigationBar(
        selectedIndex: shell.currentIndex,
        onDestinationSelected: (i) => shell.goBranch(i, initialLocation: i == shell.currentIndex),
        destinations: [
          const NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home), label: 'الرئيسية'),
          const NavigationDestination(icon: Icon(Icons.explore_outlined), selectedIcon: Icon(Icons.explore), label: 'استكشف'),
          NavigationDestination(icon: badge(Icons.chat_bubble_outline, unreadChats), label: 'المحادثات'),
          NavigationDestination(icon: badge(Icons.notifications_none, unreadNotifications), label: 'الإشعارات'),
          const NavigationDestination(icon: Icon(Icons.person_outline), selectedIcon: Icon(Icons.person), label: 'حسابي'),
        ],
      ),
    );
  }
}
