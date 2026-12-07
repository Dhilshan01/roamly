import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/theme_mode_provider.dart';
import '../auth/auth_notifier.dart';

/// Profile tab: the user's details, the dark mode switch and logout.
/// (The sync section is added in a later phase.)
/// It is a ConsumerWidget so that build() gets a `ref` to use providers.
class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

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
      body: ListView(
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
            onChanged: (v) => ref.read(themeModeProvider.notifier).setDark(v),
          ),
          ListTile(
            leading: const Icon(Icons.logout),
            title: const Text('Log out'),
            onTap: () => ref.read(authProvider.notifier).logout(),
          ),
        ],
      ),
    );
  }
}
