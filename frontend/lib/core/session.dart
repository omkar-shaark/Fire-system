import 'dart:async';

import 'package:flutter/foundation.dart';

import 'api.dart';
import 'saved_value.dart';

enum SessionStatus { opening, signedOut, signedIn }

/// Who is signed in. Stays signed in between launches until the server ends the
/// session or the user signs out. Only the token is saved, never the password.
class Session extends ChangeNotifier {
  Session(this._api, this._store);

  final PanelApi _api;
  final SavedValue _store;

  SessionStatus status = SessionStatus.opening;
  String token = '';

  /// Why the user is back at the sign-in screen, if not by choice.
  String? notice;

  Future<void> open() async {
    String? saved;
    try {
      saved = await _store.read().timeout(const Duration(seconds: 3));
    } catch (_) {
      // Unreadable storage only means signing in again.
    }
    _set(saved);
  }

  /// Throws an [ApiException] with a message to show when sign-in fails.
  Future<void> signIn(String userId, String password) async {
    final fresh = await _api.signIn(userId, password);
    try {
      await _store.write(fresh).timeout(const Duration(seconds: 3));
    } catch (_) {
      // The session still works; it just will not survive closing the app.
    }
    _set(fresh);
  }

  Future<void> signOut() async {
    final old = token;
    await _clear();
    _set(null);
    try {
      await _api.signOut(old);
    } catch (_) {
      // Signed out on this phone either way.
    }
  }

  Future<void> expire(String message) async {
    if (status != SessionStatus.signedIn) return;
    _set(null, message);
    await _clear();
  }

  Future<void> _clear() async {
    try {
      await _store.clear().timeout(const Duration(seconds: 3));
    } catch (_) {
      // Nothing more can be done; the server still decides if it is valid.
    }
  }

  void _set(String? value, [String? reason]) {
    token = value ?? '';
    notice = reason;
    status = token.isEmpty ? SessionStatus.signedOut : SessionStatus.signedIn;
    notifyListeners();
  }
}
