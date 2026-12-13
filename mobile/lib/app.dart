import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/realtime/events_socket.dart';
import 'core/router/app_router.dart';
import 'core/theme/app_theme.dart';

class MusharakaApp extends ConsumerWidget {
  const MusharakaApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Keep the real-time socket alive for the whole signed-in session.
    ref.watch(eventsSocketProvider);
    return MaterialApp.router(
      title: 'مشاركة',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      routerConfig: ref.watch(routerProvider),
      locale: const Locale('ar'),
      supportedLocales: const [Locale('ar'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
    );
  }
}
