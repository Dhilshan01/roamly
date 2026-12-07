// Entry point of the Roamly app.
//
// Flow: main() -> ProviderScope -> RoamlyApp -> MaterialApp.router
//       -> routerProvider (go_router) -> AppShell (bottom nav) -> screens.

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'core/router/app_router.dart';
import 'core/theme/app_theme.dart';
import 'core/theme/theme_mode_provider.dart';

void main() {
  // ProviderScope is the container that stores the state of every Riverpod
  // provider. It must wrap the whole app so any widget can read providers.
  runApp(
    ProviderScope(
      // Riverpod 3 retries failed providers automatically by default. We turn
      // that off: errors are handled explicitly (the sync engine has its own
      // retry/backoff), so the UI shows a clear error instead of retrying.
      retry: (retryCount, error) => null,
      child: const RoamlyApp(),
    ),
  );
}

/// The root widget. It is a ConsumerWidget (instead of a StatelessWidget)
/// so its build method receives a `ref` and can watch providers.
class RoamlyApp extends ConsumerWidget {
  const RoamlyApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp.router(
      title: 'Roamly',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      // ref.watch: when the theme mode changes (e.g. the Profile switch),
      // this widget rebuilds and the whole app switches theme instantly.
      themeMode: ref.watch(themeModeProvider),
      // The router comes from a provider so it can listen to the auth
      // state and redirect between /login and /home (see app_router.dart).
      routerConfig: ref.watch(routerProvider),
    );
  }
}
