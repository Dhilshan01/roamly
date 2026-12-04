import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// The frame around the three tabs: the current tab's screen on top and the
/// bottom NavigationBar underneath. go_router builds it (see app_router.dart)
/// and hands us the [shell], which knows which tab is active.
class AppShell extends StatelessWidget {
  const AppShell({super.key, required this.shell});

  final StatefulNavigationShell shell;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: shell, // the active branch's screen (with its own back stack)
      bottomNavigationBar: NavigationBar(
        selectedIndex: shell.currentIndex,
        // Switch tab. If the tapped tab is already active, initialLocation:
        // true sends it back to its root screen (e.g. Trip detail -> My trips).
        onDestinationSelected: (i) =>
            shell.goBranch(i, initialLocation: i == shell.currentIndex),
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
