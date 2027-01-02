import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../platform/browser.dart';

/// How this person likes the interface to look, remembered by the browser.
class Preferences {
  const Preferences({this.theme = ThemeMode.dark, this.sidebarCollapsed = false});

  final ThemeMode theme;
  final bool sidebarCollapsed;
}

final preferencesProvider = NotifierProvider<PreferencesNotifier, Preferences>(
  PreferencesNotifier.new,
);

class PreferencesNotifier extends Notifier<Preferences> {
  @override
  Preferences build() => Preferences(
    theme: readPreference('theme') == 'light' ? ThemeMode.light : ThemeMode.dark,
    sidebarCollapsed: readPreference('sidebar') == 'collapsed',
  );

  void setTheme(ThemeMode theme) {
    writePreference('theme', theme.name);
    state = Preferences(theme: theme, sidebarCollapsed: state.sidebarCollapsed);
  }

  void toggleTheme() => setTheme(state.theme == ThemeMode.dark ? ThemeMode.light : ThemeMode.dark);

  void toggleSidebar() {
    final collapsed = !state.sidebarCollapsed;
    writePreference('sidebar', collapsed ? 'collapsed' : 'expanded');
    state = Preferences(theme: state.theme, sidebarCollapsed: collapsed);
  }
}
