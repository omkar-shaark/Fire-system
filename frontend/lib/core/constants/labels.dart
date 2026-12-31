import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../shared/models/enums.dart';
import '../../shared/models/history.dart';
import '../theme/tokens.dart';

/// Shown wherever a measurement is unavailable.
const emDash = '—';

/// "AUTO" or "auto" as "Auto".
String sentenceCase(String word) =>
    word.isEmpty ? word : word[0].toUpperCase() + word.substring(1).toLowerCase();

String modeLabel(OperatingMode mode) => sentenceCase(mode.name);

String runningLabel(RunningFeedback running) => sentenceCase(running.name);

String signalLabel(SignalState state) => switch (state) {
  SignalState.active => 'Fault reported',
  SignalState.inactive => 'No fault reported',
  SignalState.unknown => 'Unknown',
  SignalState.unsupported => 'Not supported',
};

String qualityLabel(DataQuality quality) => switch (quality) {
  DataQuality.valid => 'Current',
  DataQuality.invalid => 'Invalid reading',
  DataQuality.stale => 'Stale',
  DataQuality.unknown => 'No data',
  DataQuality.unsupported => 'Not supported',
};

String connectivityLabel(Connectivity connectivity) => switch (connectivity) {
  Connectivity.online => 'Online',
  Connectivity.offline => 'Offline',
  Connectivity.neverSeen => 'Never connected',
  Connectivity.unknown => 'Unknown',
};

Color connectivityColor(Connectivity connectivity) => switch (connectivity) {
  Connectivity.online => Tokens.running,
  Connectivity.offline => Tokens.fault,
  Connectivity.neverSeen || Connectivity.unknown => Tokens.warning,
};

IconData connectivityIcon(Connectivity connectivity) => switch (connectivity) {
  Connectivity.online => Icons.sensors,
  Connectivity.offline => Icons.sensors_off,
  Connectivity.neverSeen || Connectivity.unknown => Icons.help_outline,
};

String faultLabel(FaultType type) => switch (type) {
  FaultType.pumpTrip => 'Pump trip',
  FaultType.powerFault => 'Power fault',
  FaultType.dieselFault => 'Diesel equipment fault',
  FaultType.communicationLoss => 'Communication loss',
  FaultType.invalidSensorReading => 'Invalid sensor reading',
  FaultType.pressureFault => 'Pressure fault',
  FaultType.other => 'Other fault',
};

String eventLabel(EventType type) => switch (type) {
  EventType.pumpRunning => 'Running',
  EventType.pumpStopped => 'Stopped',
  EventType.modeChanged => 'Operating mode changed',
  EventType.tripReported => 'Trip reported',
  EventType.faultReported => 'Fault reported',
  EventType.faultCleared => 'Fault cleared',
  EventType.controllerConnected => 'Controller connected',
  EventType.controllerDisconnected => 'Controller disconnected',
  EventType.other => 'Other event',
};

(IconData, Color) eventStyle(EventType type) => switch (type) {
  EventType.pumpRunning => (Icons.play_circle_outline, Tokens.running),
  EventType.pumpStopped => (Icons.stop_circle_outlined, Tokens.stopped),
  EventType.modeChanged => (Icons.tune, Tokens.accent),
  EventType.tripReported || EventType.faultReported => (
    Icons.warning_amber_rounded,
    Tokens.fault,
  ),
  EventType.faultCleared => (Icons.check_circle_outline, Tokens.running),
  EventType.controllerConnected => (Icons.sensors, Tokens.running),
  EventType.controllerDisconnected => (Icons.sensors_off, Tokens.offline),
  EventType.other => (Icons.info_outline, Tokens.textSecondary),
};

/// What an event says beyond its title, or null.
String? eventDetail(EventRecord event) {
  final parts = [
    if (event.faultType != null) faultLabel(event.faultType!),
    if (event.type == EventType.modeChanged)
      '${sentenceCase(event.previousValue ?? 'unknown')} to '
          '${sentenceCase(event.currentValue ?? 'unknown')}',
    if (event.late) 'received late',
  ];
  return parts.isEmpty ? null : parts.join(', ');
}

(IconData, Color) groupStyle(GroupType type) => switch (type) {
  GroupType.hydrant => (Icons.fire_hydrant_alt_outlined, Tokens.hydrant),
  GroupType.sprinkler => (Icons.shower_outlined, Tokens.sprinkler),
  GroupType.terraceBooster => (Icons.roofing, Tokens.terrace),
  GroupType.diesel => (Icons.local_gas_station_outlined, Tokens.diesel),
  GroupType.other => (Icons.settings_input_component, Tokens.accent),
};

/// "8.2 bar", or an em dash without a usable number.
String formatValue(double? value, String unit) =>
    value == null || !value.isFinite ? emDash : '${value.toStringAsFixed(1)} $unit';

/// "3 min" or "2 h 5 min": the length of a fault, in words.
String formatDuration(Duration value) {
  if (value.inMinutes < 1) return 'less than a minute';
  if (value.inHours < 1) return '${value.inMinutes} min';
  if (value.inDays < 1) return '${value.inHours} h ${value.inMinutes % 60} min';
  return '${value.inDays} d ${value.inHours % 24} h';
}

/// Formats UTC times in the site's own time zone, whatever the browser's.
class SiteClock {
  const SiteClock(this.offset);

  final Duration offset;

  DateTime toSite(DateTime utc) => utc.toUtc().add(offset);

  /// The UTC moment at which a site-local calendar day begins.
  DateTime startOfDay(DateTime day) =>
      DateTime.utc(day.year, day.month, day.day).subtract(offset);

  String format(DateTime? utc, [String pattern = 'd MMM yyyy, HH:mm:ss']) =>
      utc == null ? emDash : DateFormat(pattern).format(toSite(utc));
}
