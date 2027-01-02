import 'dart:math' as math;

import '../core/api.dart';
import '../core/models.dart';

enum SampleScene { running, standby, fault, offline }

/// Made-up data in the same form as the real server's, for development and
/// tests. lib/main.dart never imports it, so it is not part of a real build.
class SamplePanelApi implements PanelApi {
  /// Real accounts live on the server, never in the app.
  static const userId = String.fromEnvironment('SAMPLE_USER', defaultValue: 'saark');
  static const password = String.fromEnvironment(
    'SAMPLE_PASSWORD',
    defaultValue: 'saark2027',
  );

  SamplePanelApi([this.scene = SampleScene.running]);

  SampleScene scene;
  final DateTime _started = DateTime.now();

  @override
  Future<String> signIn(String id, String secret) async {
    await Future<void>.delayed(const Duration(milliseconds: 300));
    if (id.toLowerCase() != userId.toLowerCase() || secret != password) {
      throw const ApiException('The user ID or password is incorrect.');
    }
    return 'sample';
  }

  @override
  Future<void> signOut(String token) async {}

  @override
  Future<Panel> panel(String token) async {
    final now = DateTime.now();
    final fault = scene == SampleScene.fault;
    final running = scene == SampleScene.running;
    final offline = scene == SampleScene.offline;

    double wave(double base, int seed) =>
        base + 0.15 * math.sin(now.millisecondsSinceEpoch / 9000 + seed);
    Json pump(String id, String name, {String state = 'stopped', String mode = 'auto'}) => {
      'id': id,
      'name': name,
      'state': state,
      'mode': mode,
    };
    Json reading(String name, double? value, [String unit = 'bar']) => {
      'name': name,
      'value': value,
      'unit': unit,
      'max': unit == 'V' ? 32 : 16,
    };

    return Panel.fromJson({
      'siteName': 'Sample site',
      'online': !offline,
      'updatedAt': (offline ? _started.subtract(const Duration(minutes: 12)) : now)
          .toUtc()
          .toIso8601String(),
      'systems': [
        {
          'name': 'Hydrant',
          'readings': [reading('Upper zone', wave(8.2, 1)), reading('Lower zone', wave(8.6, 2))],
          'pumps': [
            pump('hyd-jockey', 'Jockey pump', state: running ? 'running' : 'stopped'),
            pump('hyd-main', 'Hydrant pump'),
          ],
        },
        {
          'name': 'Sprinkler',
          'readings': [
            reading('Upper zone', wave(fault ? 4.1 : 7.6, 3)),
            reading('Lower zone', wave(fault ? 4.6 : 8.0, 4)),
          ],
          'pumps': [
            pump('spr-jockey', 'Jockey pump', state: fault ? 'running' : 'stopped'),
            pump('spr-main', 'Sprinkler pump', state: fault ? 'tripped' : 'stopped'),
          ],
        },
        {
          'name': 'Terrace booster',
          'readings': <Json>[],
          'pumps': [pump('booster', 'Booster pump', mode: fault ? 'off' : 'auto')],
        },
        {
          'name': 'Diesel generator',
          'readings': [reading('Battery', fault ? null : wave(24.6, 5), 'V')],
          'pumps': [pump('diesel', 'Diesel generator')],
        },
      ],
      'faults': [
        if (fault)
          {
            'title': 'Sprinkler pump tripped',
            'place': 'Sprinkler',
            'pumpId': 'spr-main',
            'since': now.subtract(const Duration(minutes: 9)).toUtc().toIso8601String(),
          },
      ],
    });
  }
}
