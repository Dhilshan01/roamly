import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/sync/sync_status.dart';
import 'offline_banner.dart';
import 'sync_status_badge.dart';

/// The frame around the three tabs. go_router builds it (see app_router.dart)
/// and hands us the [shell], which knows which tab is active.
///
///   - Phones: the tab's screen with a bottom NavigationBar.
///   - Wide screens (tablets, landscape, 840 px+): a NavigationRail on the
///     left instead, so the content gets the full height.
///
/// The OfflineBanner sits under the content on every tab, so it only has to
/// be added in this one place. The shell also tells the user (snackbar) when
/// a sync ends in a conflict or a rejected change, wherever they are.
class AppShell extends ConsumerWidget {
  const AppShell({super.key, required this.shell});

  final StatefulNavigationShell shell;

  static const _wideBreakpoint = 840.0;

  // Switch tab. If the tapped tab is already active, initialLocation: true
  // sends it back to its root screen (e.g. Trip detail -> My trips).
  void _select(int i) =>
      shell.goBranch(i, initialLocation: i == shell.currentIndex);

  /// Shows a snackbar with a 'Details' button that opens the sync sheet.
  void _tell(BuildContext context, String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 6),
        action: SnackBarAction(
          label: 'Details',
          onPressed: () => showSyncDetailsSheet(context),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // React only when the NUMBER of conflicts / failed changes goes up
    // (select() ignores every other change of the sync status).
    ref.listen<int>(syncStatusProvider.select((s) => s.notices.length), (
      before,
      now,
    ) {
      if (before != null && now > before) {
        _tell(
          context,
          'Someone changed this on another device. Their version was kept.',
        );
      }
    });
    ref.listen<int>(syncStatusProvider.select((s) => s.failedCount), (
      before,
      now,
    ) {
      if (before != null && now > before) {
        _tell(context, "A change couldn't be saved on the server.");
      }
    });

    final content = Column(
      children: [
        Expanded(child: shell), // the active branch (with its own back stack)
        const OfflineBanner(),
      ],
    );

    final wide = MediaQuery.sizeOf(context).width >= _wideBreakpoint;
    if (wide) {
      return Scaffold(
        body: Row(
          children: [
            SafeArea(
              child: NavigationRail(
                selectedIndex: shell.currentIndex,
                onDestinationSelected: _select,
                labelType: NavigationRailLabelType.all,
                destinations: const [
                  NavigationRailDestination(
                    icon: Icon(Icons.explore_outlined),
                    selectedIcon: Icon(Icons.explore),
                    label: Text('Home'),
                  ),
                  NavigationRailDestination(
                    icon: Icon(Icons.luggage_outlined),
                    selectedIcon: Icon(Icons.luggage),
                    label: Text('Trips'),
                  ),
                  NavigationRailDestination(
                    icon: Icon(Icons.person_outline),
                    selectedIcon: Icon(Icons.person),
                    label: Text('Profile'),
                  ),
                ],
              ),
            ),
            const VerticalDivider(width: 1),
            Expanded(child: content),
          ],
        ),
      );
    }

    return Scaffold(
      body: content,
      bottomNavigationBar: NavigationBar(
        selectedIndex: shell.currentIndex,
        onDestinationSelected: _select,
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.explore_outlined),
            selectedIcon: Icon(Icons.explore),
            label: 'Home',
          ),
          NavigationDestination(
            icon: Icon(Icons.luggage_outlined),
            selectedIcon: Icon(Icons.luggage),
            label: 'Trips',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline),
            selectedIcon: Icon(Icons.person),
            label: 'Profile',
          ),
        ],
      ),
    );
  }
}
