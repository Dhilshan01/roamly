import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/theme_mode_provider.dart';

/// Profile tab. For now it only has the dark mode switch.
/// It is a ConsumerWidget so that build() gets a `ref` to use providers.
class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // watch: this screen rebuilds whenever the theme mode changes.
    final mode = ref.watch(themeModeProvider);

    // In "system" mode we ask the phone whether it is currently dark,
    // so the switch always shows what the user actually sees.
    final isDark = mode == ThemeMode.dark ||
        (mode == ThemeMode.system &&
            MediaQuery.platformBrightnessOf(context) == Brightness.dark);

    return Scaffold(
      appBar: AppBar(title: const Text('Profile')),
      body: ListView(
        children: [
          SwitchListTile(
            secondary: const Icon(Icons.dark_mode_outlined),
            title: const Text('Dark mode'),
            value: isDark,
            // read (not watch) inside a callback: we only need to call a
            // method once, not subscribe to changes.
            onChanged: (v) => ref.read(themeModeProvider.notifier).setDark(v),
          ),
        ],
      ),
    );
  }
}
