import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:saark_fire/app.dart';
import 'package:saark_fire/core/network/api_client.dart';
import 'package:saark_fire/core/network/live_connection.dart';
import 'package:saark_fire/core/network/providers.dart';
import 'package:saark_fire/shared/models/json.dart';

const reportedAt = '2026-12-31T10:00:00.000Z';

Json equipmentJson(
  String id,
  String name, {
  String type = 'MAIN_PUMP',
  String mode = 'AUTO',
  String running = 'STOPPED',
  String trip = 'INACTIVE',
  bool stale = false,
  List<Json> faults = const [],
}) => {
  'id': id,
  'equipmentIdentifier': id,
  'equipmentType': type,
  'displayName': name,
  'connectivity': stale ? 'OFFLINE' : 'ONLINE',
  'quality': stale ? 'STALE' : 'VALID',
  'current': stale
      ? {'mode': 'UNKNOWN', 'running': 'UNKNOWN', 'trip': 'UNKNOWN'}
      : {'mode': mode, 'running': running, 'trip': trip},
  'lastKnown': {'mode': mode, 'running': running, 'trip': trip},
  'sourceTimestamp': reportedAt,
  'faultSignals': [
    {'faultType': 'POWER_FAULT', 'state': stale ? 'UNKNOWN' : 'INACTIVE'},
  ],
  'activeFaults': faults,
};

Json sensorJson(
  String id,
  String name,
  Object? value, {
  String unit = 'bar',
  String metric = 'PRESSURE',
  String quality = 'VALID',
  String? equipmentId,
}) => {
  'id': id,
  'sensorIdentifier': id,
  'displayName': name,
  'metricType': metric,
  'unit': unit,
  'equipmentId': equipmentId,
  'value': value,
  'quality': quality,
  'lastValidValue': 8.2,
  'lastValidAt': reportedAt,
};

const tripFault = {'id': 'f1', 'faultType': 'PUMP_TRIP', 'occurredAt': reportedAt};

/// The demonstration site, with switches for the conditions under test.
Json dashboardJson({
  bool running = false,
  bool tripped = false,
  bool offline = false,
  Object? battery = 24.6,
  bool simulation = true,
}) {
  final faults = tripped ? [tripFault] : <Json>[];
  Json pump(String id, String name, {String type = 'MAIN_PUMP'}) =>
      equipmentJson(id, name, type: type, stale: offline);
  Json pressure(String id, String name, double value) => sensorJson(
    id,
    name,
    offline ? null : value,
    quality: offline ? 'STALE' : 'VALID',
  );
  Json group(String type, String name, List<Json> sensors, List<Json> equipment, [int faults = 0]) =>
      {
        'id': type,
        'type': type,
        'name': name,
        'activeFaults': faults,
        'sensors': sensors,
        'equipment': equipment,
      };
  return {
    'simulation': simulation,
    'ingestion': {'brokerConnected': true},
    'controllers': [
      {
        'name': 'Fire Controller 1',
        'connectivity': offline ? 'OFFLINE' : 'ONLINE',
        'lastSeenAt': reportedAt,
      },
    ],
    'summary': {
      'equipment': 6,
      'running': running && !offline ? 1 : 0,
      'activeFaults': faults.length + (offline ? 1 : 0),
      'offline': offline ? 6 : 0,
    },
    'siteFaults': [
      if (offline) {'id': 'c1', 'faultType': 'COMMUNICATION_LOSS', 'occurredAt': reportedAt},
    ],
    'groups': [
      group(
        'HYDRANT',
        'Hydrant System',
        [
          pressure('HYD-P-UP', 'Hydrant Upper Zone Pressure', 8.2),
          pressure('HYD-P-LOW', 'Hydrant Lower Zone Pressure', 8.4),
        ],
        [
          pump('HYD-JP-01', 'Hydrant Jockey Pump'),
          equipmentJson(
            'HYD-MP-01',
            'Hydrant Pump',
            running: running ? 'RUNNING' : 'STOPPED',
            trip: tripped ? 'ACTIVE' : 'INACTIVE',
            stale: offline,
            faults: faults,
          ),
        ],
        faults.length,
      ),
      group(
        'SPRINKLER',
        'Sprinkler System',
        [
          pressure('SPR-P-UP', 'Sprinkler Upper Zone Pressure', 7.8),
          pressure('SPR-P-LOW', 'Sprinkler Lower Zone Pressure', 8),
        ],
        [pump('SPR-JP-01', 'Sprinkler Jockey Pump'), pump('SPR-MP-01', 'Sprinkler Pump')],
      ),
      group('TERRACE_BOOSTER', 'Terrace Booster System', [], [
        pump('TER-BP-01', 'Terrace Booster Pump'),
      ]),
      group(
        'DIESEL',
        'Diesel System',
        [
          sensorJson(
            'DSL-BAT',
            'Diesel Battery Voltage',
            battery,
            unit: 'V',
            metric: 'VOLTAGE',
            quality: battery == null ? 'UNKNOWN' : 'VALID',
            equipmentId: 'DSL-01',
          ),
        ],
        [pump('DSL-01', 'Diesel Equipment', type: 'DIESEL_EQUIPMENT')],
      ),
    ],
  };
}

/// Stands in for the server: canned answers plus a controllable live stream.
class FakeServer {
  bool signedIn = true;
  bool reachable = true;
  Json dashboard = dashboardJson();
  Json faults = {'data': <Json>[], 'page': 1, 'pageSize': 25, 'total': 0};
  Json events = {'data': <Json>[], 'page': 1, 'pageSize': 25, 'total': 0};
  Json telemetry = {'series': <Json>[]};
  final requests = <Uri>[];
  LiveCallbacks? live;

  http.Response _json(Object body, [int status = 200]) => http.Response(
    jsonEncode(body),
    status,
    headers: {'content-type': 'application/json; charset=utf-8'},
  );

  Future<http.Response> _handle(http.Request request) async {
    if (!reachable) throw http.ClientException('offline');
    requests.add(request.url);
    final path = request.url.path.replaceFirst('/api/v1/', '');
    if (path == 'app-info') {
      return _json({
        'version': '1.0.0',
        'support': {'name': 'SAARK administrator', 'email': 'help@example.com', 'phone': ''},
      });
    }
    if (path == 'auth/login') {
      final password = (jsonDecode(request.body) as Json)['password'];
      if (password != 'right') {
        return _json({'message': 'The user ID or password is incorrect.'}, 401);
      }
      signedIn = true;
      return _json({'expiresAt': reportedAt});
    }
    if (path == 'auth/logout') {
      signedIn = false;
      return http.Response('', 204);
    }
    if (!signedIn) return _json({'message': 'Your session has ended.'}, 401);
    if (path == 'me') {
      return _json({
        'userId': 'mumbai_fire',
        'displayName': 'Mumbai',
        'sites': [
          {
            'id': 's1',
            'name': 'Mumbai Fire Installation',
            'location': 'Mumbai',
            'timezone': 'Asia/Kolkata',
            'utcOffsetMinutes': 330,
            'role': 'CLIENT_VIEWER',
          },
        ],
      });
    }
    if (path.endsWith('/dashboard')) return _json(dashboard);
    if (path.endsWith('/faults')) return _json(faults);
    if (path.endsWith('/events')) return _json(events);
    if (path.endsWith('/telemetry')) return _json(telemetry);
    if (path.startsWith('equipment/')) return _json({'recentEvents': <Json>[]});
    return _json({'message': 'Not found'}, 404);
  }

  void push([Json? next]) {
    if (next != null) dashboard = next;
    live?.onSnapshot(jsonEncode(dashboard));
  }

  Widget app() => ProviderScope(
    retry: (_, _) => null,
    overrides: [
      apiClientProvider.overrideWithValue(
        ApiClient(client: MockClient(_handle), baseUri: Uri.parse('http://test')),
      ),
      liveConnectorProvider.overrideWithValue((uri, callbacks) {
        live = callbacks;
        return _FakeConnection();
      }),
    ],
    child: const SaarkFireApp(),
  );
}

class _FakeConnection implements LiveConnection {
  @override
  void close() {}
}

const desktop = Size(1440, 900);
const tablet = Size(820, 1180);
const mobile = Size(360, 740);

extension PumpApp on WidgetTester {
  /// Starts the app at a window size and, if signed in, delivers a snapshot.
  Future<void> open(FakeServer server, {Size size = desktop}) async {
    view.devicePixelRatio = 1;
    view.physicalSize = size;
    addTearDown(view.reset);
    await pumpWidget(server.app());
    await settle();
    server.push();
    await settle();
  }

  /// pumpAndSettle would never return while a progress indicator is spinning.
  Future<void> settle() async {
    for (var i = 0; i < 8; i += 1) {
      await pump(const Duration(milliseconds: 60));
    }
  }

  /// Ends timers so the test can finish cleanly.
  Future<void> close() async {
    await pumpWidget(const SizedBox.shrink());
    await pump(const Duration(seconds: 1));
  }
}
