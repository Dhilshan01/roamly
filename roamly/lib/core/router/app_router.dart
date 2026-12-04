// All of the app's routes (URLs) are defined in this one file.
//
// The router is exposed as a Riverpod provider rather than a global variable.
// In lesson 2 this provider will watch the auth state and add a `redirect`
// that sends logged-out users to /login.

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/auth/login_screen.dart';
import '../../features/dashboard/dashboard_screen.dart';
import '../../features/profile/profile_screen.dart';
import '../../features/trips/trip_detail_screen.dart';
import '../../features/trips/trips_screen.dart';
import '../../shared/widgets/app_shell.dart';

final routerProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    initialLocation: '/home',
    routes: [
      // Top-level route: shown full screen, WITHOUT the bottom navigation bar.
      GoRoute(
        path: '/login',
        builder: (context, state) => const LoginScreen(),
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
                  // Nested route, so the full path is /trips/:tripId.
                  // Being a child of /trips gives the detail screen a back arrow.
                  GoRoute(
                    path: ':tripId',
                    builder: (context, state) => TripDetailScreen(
                      tripId: state.pathParameters['tripId']!,
                    ),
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
