import 'enums.dart';
import 'json.dart';

class EquipmentState {
  const EquipmentState({
    this.mode = OperatingMode.unknown,
    this.running = RunningFeedback.unknown,
    this.trip = SignalState.unknown,
  });

  factory EquipmentState.fromJson(Json json) => EquipmentState(
    mode: readEnum(OperatingMode.values, json['mode'], OperatingMode.unknown),
    running: readEnum(RunningFeedback.values, json['running'], RunningFeedback.unknown),
    trip: readEnum(SignalState.values, json['trip'], SignalState.unknown),
  );

  final OperatingMode mode;
  final RunningFeedback running;
  final SignalState trip;
}

class ActiveFault {
  const ActiveFault({
    required this.id,
    required this.type,
    required this.critical,
    required this.occurredAt,
  });

  factory ActiveFault.fromJson(Json json) => ActiveFault(
    id: json['id'] as String,
    type: readEnum(FaultType.values, json['faultType'], FaultType.other),
    critical: json['severity'] != 'WARNING',
    occurredAt: readTime(json['occurredAt']),
  );

  final String id;
  final FaultType type;
  final bool critical;
  final DateTime? occurredAt;
}

class FaultSignal {
  const FaultSignal({required this.type, required this.state});

  factory FaultSignal.fromJson(Json json) => FaultSignal(
    type: readEnum(FaultType.values, json['faultType'], FaultType.other),
    state: readEnum(SignalState.values, json['state'], SignalState.unknown),
  );

  final FaultType type;
  final SignalState state;
}

/// The single visual state drawn for a piece of equipment.
enum EquipmentVisual { running, stopped, tripped, unknown }

class Equipment {
  const Equipment({
    required this.id,
    required this.identifier,
    required this.type,
    required this.name,
    required this.connectivity,
    required this.quality,
    required this.current,
    required this.lastKnown,
    required this.sourceTimestamp,
    required this.faultSignals,
    required this.activeFaults,
  });

  factory Equipment.fromJson(Json json) => Equipment(
    id: json['id'] as String,
    identifier: json['equipmentIdentifier'] as String? ?? '',
    type: json['equipmentType'] as String? ?? '',
    name: json['displayName'] as String? ?? '',
    connectivity: readEnum(Connectivity.values, json['connectivity'], Connectivity.unknown),
    quality: readEnum(DataQuality.values, json['quality'], DataQuality.unknown),
    current: EquipmentState.fromJson(json['current'] as Json? ?? const {}),
    lastKnown:
        json['lastKnown'] is Json ? EquipmentState.fromJson(json['lastKnown'] as Json) : null,
    sourceTimestamp: readTime(json['sourceTimestamp']),
    faultSignals: readList(json['faultSignals'], FaultSignal.fromJson),
    activeFaults: readList(json['activeFaults'], ActiveFault.fromJson),
  );

  final String id;
  final String identifier;
  final String type;
  final String name;
  final Connectivity connectivity;
  final DataQuality quality;

  /// What can be stated about the equipment now.
  final EquipmentState current;

  /// What it last reported, however long ago.
  final EquipmentState? lastKnown;
  final DateTime? sourceTimestamp;
  final List<FaultSignal> faultSignals;

  /// Faults still open, including any reported before contact was lost.
  final List<ActiveFault> activeFaults;

  bool get isDiesel => type.toUpperCase().contains('DIESEL');
  bool get isStale => quality == DataQuality.stale;
  bool get hasOpenTrip =>
      current.trip == SignalState.active ||
      activeFaults.any((fault) => fault.type == FaultType.pumpTrip);

  EquipmentVisual get visual {
    if (current.trip == SignalState.active) return EquipmentVisual.tripped;
    return switch (current.running) {
      RunningFeedback.running => EquipmentVisual.running,
      RunningFeedback.stopped => EquipmentVisual.stopped,
      RunningFeedback.unknown => EquipmentVisual.unknown,
    };
  }

  Equipment asUnverified() => Equipment(
    id: id,
    identifier: identifier,
    type: type,
    name: name,
    connectivity: Connectivity.unknown,
    quality: lastKnown == null ? DataQuality.unknown : DataQuality.stale,
    current: EquipmentState(
      trip: current.trip == SignalState.unsupported ? SignalState.unsupported : SignalState.unknown,
    ),
    lastKnown: lastKnown,
    sourceTimestamp: sourceTimestamp,
    faultSignals: [
      for (final signal in faultSignals) FaultSignal(type: signal.type, state: SignalState.unknown),
    ],
    activeFaults: activeFaults,
  );
}

class Sensor {
  const Sensor({
    required this.id,
    required this.identifier,
    required this.name,
    required this.metric,
    required this.unit,
    required this.equipmentId,
    required this.value,
    required this.quality,
    required this.lastValidValue,
    required this.lastValidAt,
  });

  factory Sensor.fromJson(Json json) {
    final value = readNumber(json['value']);
    final quality = readEnum(DataQuality.values, json['quality'], DataQuality.unknown);
    return Sensor(
      id: json['id'] as String,
      identifier: json['sensorIdentifier'] as String? ?? '',
      name: json['displayName'] as String? ?? '',
      metric: readEnum(MetricType.values, json['metricType'], MetricType.other),
      unit: json['unit'] as String? ?? '',
      equipmentId: json['equipmentId'] as String?,
      value: quality == DataQuality.valid ? value : null,
      quality: quality == DataQuality.valid && value == null ? DataQuality.invalid : quality,
      lastValidValue: readNumber(json['lastValidValue']),
      lastValidAt: readTime(json['lastValidAt']),
    );
  }

  final String id;
  final String identifier;
  final String name;
  final MetricType metric;
  final String unit;
  final String? equipmentId;

  /// Null unless the reading is valid and current.
  final double? value;
  final DataQuality quality;
  final double? lastValidValue;
  final DateTime? lastValidAt;

  Sensor asUnverified() => Sensor(
    id: id,
    identifier: identifier,
    name: name,
    metric: metric,
    unit: unit,
    equipmentId: equipmentId,
    value: null,
    quality: quality == DataQuality.valid ? DataQuality.stale : quality,
    lastValidValue: lastValidValue,
    lastValidAt: lastValidAt,
  );
}

class EquipmentGroup {
  const EquipmentGroup({
    required this.id,
    required this.type,
    required this.name,
    required this.activeFaults,
    required this.sensors,
    required this.equipment,
  });

  factory EquipmentGroup.fromJson(Json json) => EquipmentGroup(
    id: json['id'] as String,
    type: readEnum(GroupType.values, json['type'], GroupType.other),
    name: json['name'] as String? ?? '',
    activeFaults: readInt(json['activeFaults']),
    sensors: readList(json['sensors'], Sensor.fromJson),
    equipment: readList(json['equipment'], Equipment.fromJson),
  );

  final String id;
  final GroupType type;
  final String name;
  final int activeFaults;
  final List<Sensor> sensors;
  final List<Equipment> equipment;
}

class ControllerInfo {
  const ControllerInfo({required this.name, required this.connectivity, required this.lastSeenAt});

  factory ControllerInfo.fromJson(Json json) => ControllerInfo(
    name: json['name'] as String? ?? '',
    connectivity: readEnum(Connectivity.values, json['connectivity'], Connectivity.unknown),
    lastSeenAt: readTime(json['lastSeenAt']),
  );

  final String name;
  final Connectivity connectivity;
  final DateTime? lastSeenAt;
}

class Dashboard {
  const Dashboard({
    required this.serverTime,
    required this.simulation,
    required this.brokerConnected,
    required this.controllers,
    required this.equipmentCount,
    required this.runningCount,
    required this.offlineCount,
    required this.activeFaultCount,
    required this.siteFaults,
    required this.groups,
  });

  factory Dashboard.fromJson(Json json) {
    final summary = json['summary'] as Json? ?? const {};
    return Dashboard(
      serverTime: readTime(json['serverTime']),
      simulation: json['simulation'] == true,
      brokerConnected: (json['ingestion'] as Json?)?['brokerConnected'] == true,
      controllers: readList(json['controllers'], ControllerInfo.fromJson),
      equipmentCount: readInt(summary['equipment']),
      runningCount: readInt(summary['running']),
      offlineCount: readInt(summary['offline']),
      activeFaultCount: readInt(summary['activeFaults']),
      siteFaults: readList(json['siteFaults'], ActiveFault.fromJson),
      groups: readList(json['groups'], EquipmentGroup.fromJson),
    );
  }

  /// When the server put this snapshot together.
  final DateTime? serverTime;
  final bool simulation;
  final bool brokerConnected;
  final List<ControllerInfo> controllers;
  final int equipmentCount;

  /// Null when this browser is cut off and cannot vouch for a number.
  final int? runningCount;
  final int? offlineCount;
  final int activeFaultCount;

  /// Faults of the site as a whole, such as a controller losing contact.
  final List<ActiveFault> siteFaults;
  final List<EquipmentGroup> groups;

  Iterable<Equipment> get allEquipment => groups.expand((group) => group.equipment);
  Iterable<Sensor> get allSensors => groups.expand((group) => group.sensors);

  /// The least favorable controller state, for a one-glance indicator.
  Connectivity get connectivity {
    if (controllers.isEmpty) return Connectivity.unknown;
    const worstFirst = [
      Connectivity.offline,
      Connectivity.unknown,
      Connectivity.neverSeen,
      Connectivity.online,
    ];
    return worstFirst.firstWhere(
      (state) => controllers.any((controller) => controller.connectivity == state),
    );
  }

  /// The same dashboard with every claim about "now" withdrawn. Used when this
  /// browser has been out of contact with the server for too long.
  Dashboard asUnverified() => Dashboard(
    serverTime: serverTime,
    simulation: simulation,
    brokerConnected: brokerConnected,
    controllers: [
      for (final controller in controllers)
        ControllerInfo(
          name: controller.name,
          connectivity: Connectivity.unknown,
          lastSeenAt: controller.lastSeenAt,
        ),
    ],
    equipmentCount: equipmentCount,
    runningCount: null,
    offlineCount: null,
    activeFaultCount: activeFaultCount,
    siteFaults: siteFaults,
    groups: [
      for (final group in groups)
        EquipmentGroup(
          id: group.id,
          type: group.type,
          name: group.name,
          activeFaults: group.activeFaults,
          sensors: [for (final sensor in group.sensors) sensor.asUnverified()],
          equipment: [for (final item in group.equipment) item.asUnverified()],
        ),
    ],
  );
}
