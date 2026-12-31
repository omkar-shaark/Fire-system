/// One open live-update stream.
abstract interface class LiveConnection {
  void close();
}

class LiveCallbacks {
  const LiveCallbacks({
    required this.onSnapshot,
    required this.onExpired,
    required this.onLost,
  });

  /// Receives the JSON text of a complete dashboard.
  final void Function(String data) onSnapshot;

  /// The server ended the stream because the session is over.
  final void Function() onExpired;

  /// The stream broke. The caller decides when to open another.
  final void Function() onLost;
}

typedef LiveConnector = LiveConnection Function(Uri uri, LiveCallbacks callbacks);
