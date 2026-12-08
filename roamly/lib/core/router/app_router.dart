// All of the app's routes (URLs) are defined in this one file.
//
// Route guard: the router listens to the auth state and redirects:
//   - still reading the saved session -> /splash
//   - logged out                      -> /login (or /register)
//   - logged in                       -> away from the auth screens, to /home

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../features/auth/auth_notifier.dart';
import '../../features/auth/login_screen.dart';
import '../../features/auth/register_screen.dart';
import '../../features/auth/splash_screen.dart';
import '../../features/dashboard/dashboard_screen.dart';
import '../../features/expenses/expense_form_screen.dart';
import '../../features/itinerary/stop_form_screen.dart';
import '../../features/journal/journal_form_screen.dart';
import '../../features/profile/profile_screen.dart';
import '../../features/trips/trip_detail_screen.dart';
import '../../features/trips/trip_form_screen.dart';
import '../../features/trips/trips_screen.dart';
import '../../shared/widgets/app_shell.dart';

// The app's top navigator. Routes that use it as their parentNavigatorKey
// (the forms) are shown full screen, ABOVE the bottom navigation bar.
final _rootNavigatorKey = GlobalKey<NavigatorState>();

final routerProvider = Provider<GoRouter>((ref) {
  // The router must NOT be rebuilt when the user logs in/out (that would
  // reset navigation), so instead of ref.watch we copy the auth state into
  // a ValueNotifier. go_router re-runs `redirect` whenever it changes.
  final authState = ValueNotifier<AsyncValue<AuthState>>(const AsyncLoading());
  ref.listen(
    authProvider,
    (_, next) => authState.value = next,
    fireImmediately: true,
  );
  ref.onDispose(authState.dispose);

  return GoRouter(
    navigatorKey: _rootNavigatorKey,
    initialLocation: '/splash',
    refreshListenable: authState,
    redirect: (context, state) {
      final auth = authState.value;
      final location = state.matchedLocation;
      final onAuthScreen = location == '/login' || location == '/register';

      // 1. Still loading the saved session: wait on the splash screen.
      if (auth.isLoading && !auth.hasValue) {
        return location == '/splash' ? null : '/splash';
      }

      final loggedIn = auth.value?.isLoggedIn ?? false;

      // 2. Logged out: only the login/register screens are allowed.
      if (!loggedIn) return onAuthScreen ? null : '/login';

      // 3. Logged in: leave the splash/auth screens.
      if (onAuthScreen || location == '/splash') return '/home';

      return null; // no redirect
    },
    routes: [
      // Top-level routes: shown full screen, WITHOUT the bottom navigation bar.
      GoRoute(
        path: '/splash',
        builder: (context, state) => const SplashScreen(),
      ),
      GoRoute(path: '/login', builder: (context, state) => const LoginScreen()),
      GoRoute(
        path: '/register',
        builder: (context, state) => const RegisterScreen(),
      ),

      // StatefulShellRoute wraps its branches in a shared "shell" (AppShell,
      // which draws the bottom navigation bar). `indexedStack` keeps every
      // branch alive, so each tab remembers its own navigation stack.
      StatefulShellRoute.indexedStack(
        builder: (context, state, shell) => AppShell(shell: shell),
        branches: [
          // Branch 0: Home tab
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/home',
                builder: (context, state) => const DashboardScreen(),
              ),
            ],
          ),

          // Branch 1: Trips tab
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/trips',
                builder: (context, state) => const TripsScreen(),
                routes: [
                  // /trips/new must come BEFORE /trips/:tripId, otherwise
                  // "new" would be read as a trip id.
                  GoRoute(
                    path: 'new',
                    parentNavigatorKey: _rootNavigatorKey,
                    builder: (context, state) => const TripFormScreen(),
                  ),
                  // Nested route, so the full path is /trips/:tripId.
                  // Being a child of /trips gives the detail screen a back arrow.
                  GoRoute(
                    path: ':tripId',
                    builder: (context, state) => TripDetailScreen(
                      tripId: state.pathParameters['tripId']!,
                    ),
                    routes: [
                      GoRoute(
                        path: 'edit',
                        parentNavigatorKey: _rootNavigatorKey,
                        builder: (context, state) => TripFormScreen(
                          tripId: state.pathParameters['tripId'],
                        ),
                      ),
                      // Itinerary stops: /trips/:tripId/stops/new?day=2
                      // and /trips/:tripId/stops/:stopId
                      GoRoute(
                        path: 'stops/new',
                        parentNavigatorKey: _rootNavigatorKey,
                        builder: (context, state) => StopFormScreen(
                          tripId: state.pathParameters['tripId']!,
                          initialDay: int.tryParse(
                            state.uri.queryParameters['day'] ?? '',
                          ),
                        ),
                      ),
                      GoRoute(
                        path: 'stops/:stopId',
                        parentNavigatorKey: _rootNavigatorKey,
                        builder: (context, state) => StopFormScreen(
                          tripId: state.pathParameters['tripId']!,
                          stopId: state.pathParameters['stopId'],
                        ),
                      ),
                      // Expenses: /trips/:tripId/expenses/new and /:expenseId
                      GoRoute(
                        path: 'expenses/new',
                        parentNavigatorKey: _rootNavigatorKey,
                        builder: (context, state) => ExpenseFormScreen(
                          tripId: state.pathParameters['tripId']!,
                        ),
                      ),
                      GoRoute(
                        path: 'expenses/:expenseId',
                        parentNavigatorKey: _rootNavigatorKey,
                        builder: (context, state) => ExpenseFormScreen(
                          tripId: state.pathParameters['tripId']!,
                          expenseId: state.pathParameters['expenseId'],
                        ),
                      ),
                      // Journal: /trips/:tripId/journal/new and /:entryId
                      GoRoute(
                        path: 'journal/new',
                        parentNavigatorKey: _rootNavigatorKey,
                        builder: (context, state) => JournalFormScreen(
                          tripId: state.pathParameters['tripId']!,
                        ),
                      ),
                      GoRoute(
                        path: 'journal/:entryId',
                        parentNavigatorKey: _rootNavigatorKey,
                        builder: (context, state) => JournalFormScreen(
                          tripId: state.pathParameters['tripId']!,
                          entryId: state.pathParameters['entryId'],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),

          // Branch 2: Profile tab
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/profile',
                builder: (context, state) => const ProfileScreen(),
              ),
            ],
          ),
        ],
      ),
    ],
  );
});
