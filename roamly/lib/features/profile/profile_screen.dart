import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/theme_mode_provider.dart';
import '../../shared/widgets/confirm_dialog.dart';
import '../../shared/widgets/offline_banner.dart';
import '../../shared/widgets/sync_details_panel.dart';
import '../auth/auth_notifier.dart';

/// Profile tab: the user's details, the dark mode switch, the sync section
/// (last sync, pending / failed changes, Sync now) and logout.
/// It is a ConsumerWidget so that build() gets a `ref` to use providers.
class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  /// Logging out deletes the local database, so changes that were never sent
  /// to the server would be lost: warn first if there are any.
  Future<void> _logout(BuildContext context, WidgetRef ref) async {
    final auth = ref.read(authProvider.notifier);
    final unsynced = await auth.unsyncedChangeCount();
    if (!context.mounted) return;
    final confirmed = await confirmDialog(
      context,
      title: 'Log out?',
      message: unsynced == 0
          ? 'Your trips are safely synced. They will be downloaded again '
                'when you log back in.'
          : 'You have $unsynced change${unsynced == 1 ? '' : 's'} that '
                "haven't been synced yet. Logging out now will delete "
                '${unsynced == 1 ? 'it' : 'them'}. Connect to the internet '
                'and sync first to keep them.',
      confirmLabel: unsynced == 0 ? 'Log out' : 'Log out anyway',
      destructive: unsynced > 0,
    );
    if (confirmed) await auth.logout();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // watch: this screen rebuilds whenever the theme mode changes.
    final mode = ref.watch(themeModeProvider);
    final user = ref.watch(authProvider).value?.user;

    // In "system" mode we ask the phone whether it is currently dark,
    // so the switch always shows what the user actually sees.
    final isDark =
        mode == ThemeMode.dark ||
        (mode == ThemeMode.system &&
            MediaQuery.platformBrightnessOf(context) == Brightness.dark);

    return Scaffold(
      appBar: AppBar(title: const Text('Profile')),
      body: Column(
        children: [
          const OfflineBanner(),
          Expanded(
            child: ListView(
              children: [
                if (user != null)
                  ListTile(
                    leading: CircleAvatar(
                      child: Text(
                        user.name.isEmpty ? '?' : user.name[0].toUpperCase(),
                      ),
                    ),
                    title: Text(user.name),
                    subtitle: Text(user.email),
                  ),
                const Divider(),
                SwitchListTile(
                  secondary: const Icon(Icons.dark_mode_outlined),
                  title: const Text('Dark mode'),
                  value: isDark,
                  // read (not watch) inside a callback: we only need to call a
                  // method once, not subscribe to changes.
                  onChanged: (v) =>
                      ref.read(themeModeProvider.notifier).setDark(v),
                ),
                const Divider(),
                // Sync: the same panel as the badge's bottom sheet.
                const Padding(
                  padding: EdgeInsets.fromLTRB(16, 8, 16, 0),
                  child: _SectionTitle('Sync'),
                ),
                const Padding(
                  padding: EdgeInsets.fromLTRB(16, 8, 16, 16),
                  child: SyncDetailsPanel(showTitle: false),
                ),
                const Divider(),
                ListTile(
                  leading: const Icon(Icons.logout),
                  title: const Text('Log out'),
                  onTap: () => _logout(context, ref),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: Theme.of(context).textTheme.titleMedium
        ?.copyWith(color: Theme.of(context).colorScheme.primary),
  );
}
