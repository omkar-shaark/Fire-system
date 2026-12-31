enum OperatingMode { auto, manual, off, unknown }

enum RunningFeedback { running, stopped, unknown }

enum SignalState { active, inactive, unknown, unsupported }

enum DataQuality { valid, invalid, stale, unknown, unsupported }

enum Connectivity { online, offline, neverSeen, unknown }

enum GroupType { hydrant, sprinkler, terraceBooster, diesel, other }

enum MetricType { pressure, voltage, other }

enum FaultStatus { active, cleared }

enum FaultType {
  pumpTrip,
  powerFault,
  dieselFault,
  communicationLoss,
  invalidSensorReading,
  pressureFault,
  other,
}

enum EventType {
  pumpRunning,
  pumpStopped,
  modeChanged,
  tripReported,
  faultReported,
  faultCleared,
  controllerConnected,
  controllerDisconnected,
  other,
}
