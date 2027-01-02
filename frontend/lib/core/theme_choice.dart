import 'dart:async';

import 'package:flutter/foundation.dart';

import 'saved_value.dart';

/// Dark unless the user has switched to light on this device.
class ThemeChoice extends ChangeNotifier {
  ThemeChoice(this._saved);

  final SavedValue _saved;

  bool dark = true;

  Future<void> load() async {
    try {
      final value = await _saved.read().timeout(const Duration(seconds: 2));
      if (value != 'light') return;
      dark = false;
      notifyListeners();
    } catch (_) {
      // Unreadable storage leaves the default.
    }
  }

  void toggle() {
    dark = !dark;
    notifyListeners();
    unawaited(_save());
  }

  Future<void> _save() async {
    try {
      await _saved.write(dark ? 'dark' : 'light');
    } catch (_) {
      // Still applies until the app is closed.
    }
  }
}
