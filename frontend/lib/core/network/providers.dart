import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../shared/models/session.dart';
import '../config/app_config.dart';
import 'api_client.dart';
import 'http_client_stub.dart' if (dart.library.js_interop) 'http_client_web.dart';
import 'live_connection.dart';
import 'live_connection_stub.dart' if (dart.library.js_interop) 'live_connection_web.dart';

final apiClientProvider = Provider<ApiClient>(
  (ref) => ApiClient(client: createHttpClient(), baseUri: AppConfig.apiBase),
);

final liveConnectorProvider = Provider<LiveConnector>((ref) => connectLive);

/// Version and support contact. Available before signing in.
final appInfoProvider = FutureProvider<AppInfo>(
  (ref) async => AppInfo.fromJson(await ref.watch(apiClientProvider).get('app-info')),
);
