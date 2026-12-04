// Holds the current theme mode (system / light / dark) as app-wide state.
//
// This is a small example of the ViewModel pattern: a Notifier owns a piece
// of state, widgets watch it, and they change it only by calling its methods.

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

class ThemeModeNotifier extends Notifier<ThemeMode> {
  // build() returns the initial state: follow the phone's setting.
  @override
  ThemeMode build() => ThemeMode.system;

  // Assigning to `state` notifies every widget that watches this provider.
  void setDark(bool isDark) {
    state = isDark ? ThemeMode.dark : ThemeMode.light;
  }
}

// The provider that widgets use to reach the notifier and its state.
final themeModeProvider = NotifierProvider<ThemeModeNotifier, ThemeMode>(
  ThemeModeNotifier.new,
);
