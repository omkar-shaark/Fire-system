import 'package:flutter_test/flutter_test.dart';
import 'package:saark_fire/core/constants/labels.dart';
import 'package:saark_fire/features/history/trend_chart.dart';
import 'package:saark_fire/shared/models/dashboard.dart';
import 'package:saark_fire/shared/models/enums.dart';
import 'package:saark_fire/shared/models/history.dart';
import 'package:saark_fire/shared/models/json.dart';

import 'support/fixtures.dart';

void main() {
  test('enum names match the API spelling', () {
    expect(wireName(FaultType.invalidSensorReading), 'INVALID_SENSOR_READING');
    expect(
      readEnum(GroupType.values, 'TERRACE_BOOSTER', GroupType.other),
      GroupType.terraceBooster,
    );
    expect(
      readEnum(Connectivity.values, 'SOMETHING_NEW', Connectivity.unknown),
      Connectivity.unknown,
    );
  });

  test('missing equipment properties are unknown, never stopped or healthy', () {
    final item = Equipment.fromJson({'id': 'x'});
    expect(item.current.mode, OperatingMode.unknown);
    expect(item.current.running, RunningFeedback.unknown);
    expect(item.current.trip, SignalState.unknown);
    expect(item.visual, EquipmentVisual.unknown);
  });

  test('unusable measurements never become a number', () {
    for (final value in [null, 'NaN', double.nan, double.infinity]) {
      final sensor = Sensor.fromJson(sensorJson('s', 'S', value));
      expect(sensor.value, isNull);
      expect(sensor.quality, DataQuality.invalid);
      expect(formatValue(sensor.value, 'bar'), emDash);
    }
    expect(Sensor.fromJson(sensorJson('s', 'S', 8.2, quality: 'STALE')).value, isNull);
    expect(formatValue(double.nan, 'bar'), emDash);
  });

  test('withdrawing current claims keeps last known state and open faults', () {
    final dashboard = Dashboard.fromJson(dashboardJson(running: true, tripped: true));
    final view = dashboard.asUnverified();
    final pump = view.allEquipment.firstWhere((item) => item.id == 'HYD-MP-01');
    expect(pump.current.running, RunningFeedback.unknown);
    expect(pump.lastKnown!.running, RunningFeedback.running);
    expect(pump.hasOpenTrip, isTrue);
    expect(view.activeFaultCount, 1);
    expect(view.runningCount, isNull);
    expect(view.connectivity, Connectivity.unknown);
    expect(view.allSensors.every((sensor) => sensor.value == null), isTrue);
  });

  test('times are shown at the site, not at the browser', () {
    const clock = SiteClock(Duration(hours: 5, minutes: 30));
    expect(clock.format(DateTime.utc(2026, 12, 31, 20), 'd MMM yyyy, HH:mm'), '1 Jan 2027, 01:30');
    expect(clock.startOfDay(DateTime(2026, 12, 31)), DateTime.utc(2026, 12, 30, 18, 30));
    expect(clock.format(null), emDash);
  });

  test('chart lines break where data is missing', () {
    TrendPoint at(int minute) =>
        TrendPoint(time: DateTime.utc(2026, 1, 1, 0, minute), average: 8, min: 8, max: 8);
    final spots = spotsWithGaps(
      [at(0), at(5), at(20)],
      const Duration(minutes: 5),
      (time) => time.minute.toDouble(),
    );
    expect(spots.map((spot) => spot.isNull()), [false, false, true, false]);
  });

  test('axis intervals are round numbers', () {
    expect(niceInterval(0.23), closeTo(0.5, 1e-9));
    expect(niceInterval(3), 5);
    expect(niceInterval(10), 10);
  });

  test('time labels are whole hours or days apart', () {
    expect(timeInterval(95), 120);
    expect(timeInterval(1440), 1440);
    expect(timeInterval(3000), 3 * 1440);
  });
}
