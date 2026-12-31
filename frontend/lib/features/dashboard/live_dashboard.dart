import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants/labels.dart';
import '../../core/network/api_client.dart';
import '../../core/network/live_connection.dart';
import '../../core/network/providers.dart';
import '../../shared/models/dashboard.dart';
import '../../shared/models/json.dart';
import '../auth/auth_controller.dart';

/// This browser's link to the server. It says nothing about the controllers.
enum LinkStatus { connecting, live, reconnecting }

class LiveState {
  const LiveState({
    this.link = LinkStatus.connecting,
    this.snapshot,
    this.verified = true,
    this.error,
  });

  final LinkStatus link;
  final Dashboard? snapshot;

  /// False once the snapshot is too old to describe the present.
  final bool verified;
  final String? error;

  /// What the interface may show.
  Dashboard? get view => verified ? snapshot : snapshot?.asUnverified();
}

final liveDashboardProvider = NotifierProvider<LiveDashboard, LiveState>(LiveDashboard.new);

final siteClockProvider = Provider<SiteClock>(
  (ref) => SiteClock(ref.watch(currentSiteProvider)?.utcOffset ?? Duration.zero),
);

class LiveDashboard extends Notifier<LiveState> {
  /// The server sends at least every 5 seconds, so this much silence means the
  /// connection is dead even if the browser has not noticed.
  static const silenceLimit = Duration(seconds: 15);
  static const _maxRetryDelay = Duration(seconds: 30);

  late String _siteId;
  LiveConnection? _connection;
  Timer? _retry;
  Timer? _watchdog;
  DateTime _lastSnapshot = DateTime.now();
  int _failures = 0;
  bool _disposed = false;

  @override
  LiveState build() {
    ref.onDispose(() {
      _disposed = true;
      _connection?.close();
      _retry?.cancel();
      _watchdog?.cancel();
    });
    final site = ref.watch(currentSiteProvider);
    if (site == null) return const LiveState();
    _siteId = site.id;
    Future.microtask(_connect);
    _watchdog = Timer.periodic(const Duration(seconds: 5), (_) => _checkSilence());
    return const LiveState();
  }

  void _connect() {
    if (_disposed) return;
    _connection?.close();
    _lastSnapshot = DateTime.now();
    final uri = ref.read(apiClientProvider).uri('sites/$_siteId/live');
    _connection = ref.read(liveConnectorProvider)(
      uri,
      LiveCallbacks(
        onSnapshot: _onSnapshot,
        onExpired: () => unawaited(ref.read(authProvider.notifier).restore()),
        onLost: _onLost,
      ),
    );
  }

  void _onSnapshot(String data) {
    if (_disposed) return;
    final Dashboard snapshot;
    try {
      snapshot = Dashboard.fromJson(jsonDecode(data) as Json);
    } catch (_) {
      return; // Never show half-understood data; the silence check takes over.
    }
    _failures = 0;
    _lastSnapshot = DateTime.now();
    state = LiveState(link: LinkStatus.live, snapshot: snapshot);
  }

  void _onLost() {
    if (_disposed) return;
    _connection?.close();
    _connection = null;
    state = LiveState(
      link: LinkStatus.reconnecting,
      snapshot: state.snapshot,
      verified: state.verified,
      error: state.error,
    );
    final delay = Duration(seconds: 1 << _failures.clamp(0, 5));
    _failures += 1;
    _retry?.cancel();
    _retry = Timer(delay > _maxRetryDelay ? _maxRetryDelay : delay, _recover);
  }

  /// A plain request first: it refreshes the snapshot and reveals an expired
  /// session, neither of which a failed EventSource can do.
  Future<void> _recover() async {
    try {
      final json = await ref.read(apiClientProvider).get('sites/$_siteId/dashboard');
      if (_disposed) return;
      state = LiveState(link: LinkStatus.reconnecting, snapshot: Dashboard.fromJson(json));
      _connect();
    } on ApiException catch (error) {
      if (_disposed) return;
      state = LiveState(
        link: LinkStatus.reconnecting,
        snapshot: state.snapshot,
        verified: state.verified,
        error: error.message,
      );
      if (!error.isUnauthorized) _onLost();
    }
  }

  void _checkSilence() {
    if (_disposed || DateTime.now().difference(_lastSnapshot) < silenceLimit) return;
    if (state.snapshot != null && state.verified) {
      state = LiveState(
        link: LinkStatus.reconnecting,
        snapshot: state.snapshot,
        verified: false,
        error: state.error,
      );
    }
    if (_connection != null) _onLost();
  }

  /// For the retry button on the error screen.
  void retryNow() {
    _retry?.cancel();
    _failures = 0;
    unawaited(_recover());
  }
}
