import 'dart:async';

import 'package:flutter/foundation.dart';

import 'api.dart';
import 'models.dart';

/// This phone's link to the server. The fire panel's own link is [Panel.online].
enum LinkStatus { checking, live, lost }

/// Fetches the panel status every few seconds while the app is on screen.
class PanelController extends ChangeNotifier {
  PanelController({required this.load, required this.onSignedOut, DateTime Function()? now})
    : _now = now ?? DateTime.now;

  final Future<Panel> Function() load;
  final void Function(String message) onSignedOut;
  final DateTime Function() _now;

  static const interval = Duration(seconds: 3);
  static const _longestWait = Duration(seconds: 15);

  /// Readings older than this no longer describe the present.
  static const staleAfter = Duration(seconds: 15);

  LinkStatus link = LinkStatus.checking;
  String? error;

  Panel? _panel;
  DateTime? _receivedAt;
  Timer? _next;
  Future<void>? _running;
  int _failures = 0;
  bool _visible = true;
  bool _disposed = false;

  /// What may be shown: once out of date, the states and readings are removed.
  Panel? get panel => link == LinkStatus.live ? _panel : _panel?.withoutContact();

  /// Safe to call at any time; a request already under way is shared.
  Future<void> refresh() => _running ??= _fetch().whenComplete(() => _running = null);

  /// Stops using data and battery in the background, and catches up at once on
  /// return without passing off old readings as current.
  void setVisible(bool visible) {
    _visible = visible;
    _next?.cancel();
    if (!visible || _disposed) return;
    if (_isStale && link == LinkStatus.live) {
      link = LinkStatus.checking;
      notifyListeners();
    }
    unawaited(refresh());
  }

  bool get _isStale =>
      _receivedAt == null || _now().difference(_receivedAt!) >= staleAfter;

  Future<void> _fetch() async {
    _next?.cancel();
    try {
      final fresh = await load();
      if (_disposed) return;
      _panel = fresh;
      _receivedAt = _now();
      _failures = 0;
      error = null;
      link = LinkStatus.live;
      notifyListeners();
    } on ApiException catch (failure) {
      if (_disposed) return;
      if (failure.signedOut) {
        onSignedOut(failure.message);
        return;
      }
      _fail(failure.message);
    } catch (_) {
      if (_disposed) return;
      _fail('Something went wrong while reading the panel.');
    }
    if (!_visible || _disposed) return;
    final wait = interval * (1 << _failures.clamp(0, 3));
    _next = Timer(wait > _longestWait ? _longestWait : wait, () => unawaited(refresh()));
  }

  /// One missed update is normal on a phone; only a lasting gap is reported.
  void _fail(String message) {
    _failures += 1;
    error = message;
    if (_isStale) link = LinkStatus.lost;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _next?.cancel();
    super.dispose();
  }
}
