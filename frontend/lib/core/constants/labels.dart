import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../shared/models/enums.dart';
import '../../shared/models/history.dart';
import '../theme/palette.dart';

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

(IconData, Color) eventStyle(EventType type, Palette p) => switch (type) {
  EventType.pumpRunning => (Icons.play_arrow_rounded, p.running),
  EventType.pumpStopped => (Icons.stop_rounded, p.stopped),
  EventType.modeChanged => (Icons.tune_rounded, p.accent),
  EventType.tripReported ||
  EventType.faultReported => (Icons.warning_amber_rounded, p.criticalText),
  EventType.faultCleared => (Icons.check_rounded, p.running),
  EventType.controllerConnected => (Icons.sensors_rounded, p.running),
  EventType.controllerDisconnected => (Icons.sensors_off_rounded, p.warning),
  EventType.other => (Icons.info_outline_rounded, p.textSecondary),
};

/// An event that opens a fault, as opposed to a normal change or a recovery.
bool isFaultEvent(EventType type) =>
    type == EventType.tripReported || type == EventType.faultReported;

/// What an event says beyond its title, or null.
String? eventDetail(EventRecord event) {
  final parts = [
    if (event.faultType != null) faultLabel(event.faultType!),
    if (event.late) 'received late',
  ];
  return parts.isEmpty ? null : parts.join(', ');
}

/// The reported state before and after, or null if the event has no such pair.
(String, String)? eventChange(EventRecord event) {
  final before = event.previousValue;
  final after = event.currentValue;
  if (before == null || after == null) return null;
  String words(String value) => sentenceCase(value.replaceAll('_', ' '));
  return (words(before), words(after));
}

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
  DateTime startOfDay(DateTime day) => DateTime.utc(day.year, day.month, day.day).subtract(offset);

  String format(DateTime? utc, [String pattern = 'd MMM yyyy, HH:mm:ss']) =>
      utc == null ? emDash : DateFormat(pattern).format(toSite(utc));
}
