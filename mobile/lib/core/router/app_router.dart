import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/admin/presentation/admin_screens.dart';
import '../../features/auth/application/auth_controller.dart';
import '../../features/auth/data/app_user.dart';
import '../../features/auth/presentation/login_screen.dart';
import '../../features/auth/presentation/register_screen.dart';
import '../../features/auth/presentation/splash_screen.dart';
import '../../features/chat/presentation/chat_screen.dart';
import '../../features/chat/presentation/conversations_screen.dart';
import '../../features/home/presentation/home_screen.dart';
import '../../features/medications/presentation/medication_donate_screen.dart';
import '../../features/medications/presentation/medication_donation_detail_screen.dart';
import '../../features/medications/presentation/medication_request_detail_screen.dart';
import '../../features/medications/presentation/medication_request_screen.dart';
import '../../features/medications/presentation/my_medications_screen.dart';
import '../../features/notifications/presentation/notifications_screen.dart';
import '../../features/profile/presentation/profile_screens.dart';
import '../../features/resources/presentation/donation_detail_screen.dart';
import '../../features/resources/presentation/donation_form_screen.dart';
import '../../features/resources/presentation/explore_screen.dart';
import '../../features/resources/presentation/my_resources_screen.dart';
import '../../features/resources/presentation/request_detail_screen.dart';
import '../../features/resources/presentation/request_form_screen.dart';
import '../../features/wishlist/presentation/wishlist_screen.dart';
import 'app_shell.dart';

const _publicRoutes = {'/login', '/register'};

/// Pure redirect rule, kept separate so it can be unit tested.
String? authRedirect({required AsyncValue<AppUser?> auth, required String location}) {
  if (auth.isLoading && !auth.hasValue) return location == '/splash' ? null : '/splash';
  final user = auth.valueOrNull;
  final isPublic = _publicRoutes.contains(location);
  if (user == null) return isPublic ? null : '/login';
  if (isPublic || location == '/splash') return '/home';
  if (location.startsWith('/admin') && !user.isAdmin) return '/home';
  final donorOnly = ['/resources/donations/new', '/resources/requests/new', '/medications/donate', '/medications/request'];
  if (donorOnly.contains(location) && !user.canDonate) return '/home';
  return null;
}

int _id(GoRouterState state) => int.parse(state.pathParameters['id']!);

final _rootKey = GlobalKey<NavigatorState>();

final routerProvider = Provider<GoRouter>((ref) {
  // Re-evaluate redirects whenever the session changes, without rebuilding the router.
  final refresh = ValueNotifier<int>(0);
  ref
    ..listen(authControllerProvider, (_, _) => refresh.value++)
    ..onDispose(refresh.dispose);

  GoRoute full(String path, Widget Function(GoRouterState) builder) =>
      GoRoute(path: path, parentNavigatorKey: _rootKey, builder: (_, state) => builder(state));

  return GoRouter(
    navigatorKey: _rootKey,
    initialLocation: '/splash',
    refreshListenable: refresh,
    redirect: (_, state) => authRedirect(auth: ref.read(authControllerProvider), location: state.matchedLocation),
    routes: [
      GoRoute(path: '/splash', builder: (_, _) => const SplashScreen()),
      GoRoute(path: '/login', builder: (_, _) => const LoginScreen()),
      GoRoute(path: '/register', builder: (_, _) => const RegisterScreen()),
      StatefulShellRoute.indexedStack(
        builder: (_, _, shell) => AppShell(shell: shell),
        branches: [
          StatefulShellBranch(routes: [GoRoute(path: '/home', builder: (_, _) => const HomeScreen())]),
          StatefulShellBranch(routes: [GoRoute(path: '/explore', builder: (_, _) => const ExploreScreen())]),
          StatefulShellBranch(routes: [GoRoute(path: '/chats', builder: (_, _) => const ConversationsScreen())]),
          StatefulShellBranch(
            routes: [GoRoute(path: '/notifications', builder: (_, _) => const NotificationsScreen())],
          ),
          StatefulShellBranch(routes: [GoRoute(path: '/profile', builder: (_, _) => const ProfileScreen())]),
        ],
      ),
      full('/resources/donations/new', (_) => const DonationFormScreen()),
      full('/resources/donations/:id', (s) => DonationDetailScreen(id: _id(s))),
      full('/resources/requests/new', (_) => const RequestFormScreen()),
      full('/resources/requests/:id', (s) => RequestDetailScreen(id: _id(s))),
      full('/my/resources', (_) => const MyResourcesScreen()),
      full('/my/medications', (_) => const MyMedicationsScreen()),
      full('/medications/donate', (_) => const MedicationDonateScreen()),
      full('/medications/request', (_) => const MedicationRequestScreen()),
      full('/medications/donations/:id', (s) => MedicationDonationDetailScreen(id: _id(s))),
      full('/medications/requests/:id', (s) => MedicationRequestDetailScreen(id: _id(s))),
      full('/wishlist', (_) => const WishlistScreen()),
      full('/chats/:id', (s) => ChatScreen(conversationId: _id(s))),
      full('/profile/edit', (_) => const EditProfileScreen()),
      full('/profile/password', (_) => const ChangePasswordScreen()),
      full('/admin/verifications', (_) => const VerificationsScreen()),
      full('/admin/reviews', (_) => const ResourceReviewsScreen()),
      full('/admin/users', (_) => const UsersAdminScreen()),
      full('/admin/audit', (_) => const AuditLogScreen()),
    ],
  );
});
