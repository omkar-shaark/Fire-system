import 'dart:js_interop';

import 'package:web/web.dart' as web;

import 'live_connection.dart';

/// Uses the browser's EventSource. It cannot set request headers, so the
/// HttpOnly session cookie authenticates it and no token goes in the URL.
LiveConnection connectLive(Uri uri, LiveCallbacks callbacks) =>
    _EventSourceConnection(uri, callbacks);

class _EventSourceConnection implements LiveConnection {
  _EventSourceConnection(Uri uri, LiveCallbacks callbacks)
    : _source = web.EventSource(
        uri.toString(),
        web.EventSourceInit(withCredentials: true),
      ) {
    _source.addEventListener(
      'snapshot',
      ((web.MessageEvent event) {
        final data = event.data;
        if (!_closed && data.isA<JSString>()) {
          callbacks.onSnapshot((data! as JSString).toDart);
        }
      }).toJS,
    );
    _source.addEventListener(
      'session-expired',
      ((web.Event _) {
        if (_closed) return;
        close();
        callbacks.onExpired();
      }).toJS,
    );
    _source.addEventListener(
      'error',
      ((web.Event _) {
        if (_closed) return;
        // Reconnecting is left to the caller, which also checks the session:
        // EventSource does not say whether an error was a refused login.
        close();
        callbacks.onLost();
      }).toJS,
    );
  }

  final web.EventSource _source;
  bool _closed = false;

  @override
  void close() {
    _closed = true;
    _source.close();
  }
}
