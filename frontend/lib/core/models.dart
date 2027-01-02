// What the panel reports. Anything missing or malformed becomes "unknown" or
// null, never zero, "stopped" or another value that looks healthy.

typedef Json = Map<String, dynamic>;

enum PumpState { running, stopped, tripped, unknown }

enum PumpMode { auto, manual, off, unknown }

class Pump {
  const Pump({required this.id, required this.name, required this.state, required this.mode});

  factory Pump.fromJson(Json json) => Pump(
    id: _text(json['id']),
    name: _text(json['name'], 'Pump'),
    state: _enum(PumpState.values, json['state'], PumpState.unknown),
    mode: _enum(PumpMode.values, json['mode'], PumpMode.unknown),
  );

  final String id;
  final String name;
  final PumpState state;
  final PumpMode mode;

  Pump withoutContact() =>
      Pump(id: id, name: name, state: PumpState.unknown, mode: PumpMode.unknown);
}

/// A measured value, such as a zone pressure or a battery voltage.
class Reading {
  const Reading({required this.name, required this.unit, this.value, this.max});

  factory Reading.fromJson(Json json) {
    final value = json['value'];
    final max = json['max'];
    return Reading(
      name: _text(json['name'], 'Reading'),
      unit: _text(json['unit']),
      value: value is num && value.isFinite ? value.toDouble() : null,
      max: max is num && max.isFinite && max > 0 ? max.toDouble() : null,
    );
  }

  final String name;
  final String unit;
  final double? value;

  /// The top of the gauge's scale. Without it, only the number is shown.
  final double? max;

  Reading withoutContact() => Reading(name: name, unit: unit, max: max);
}

class PumpSystem {
  const PumpSystem({required this.name, required this.readings, required this.pumps});

  factory PumpSystem.fromJson(Json json) => PumpSystem(
    name: _text(json['name'], 'System'),
    readings: _list(json['readings'], Reading.fromJson),
    pumps: _list(json['pumps'], Pump.fromJson),
  );

  final String name;
  final List<Reading> readings;
  final List<Pump> pumps;

  PumpSystem withoutContact() => PumpSystem(
    name: name,
    readings: [for (final reading in readings) reading.withoutContact()],
    pumps: [for (final pump in pumps) pump.withoutContact()],
  );
}

class Fault {
  const Fault({required this.title, required this.place, this.pumpId, this.since});

  factory Fault.fromJson(Json json) => Fault(
    title: _text(json['title'], 'Fault'),
    place: _text(json['place']),
    pumpId: json['pumpId'] is String ? json['pumpId'] as String : null,
    since: _time(json['since']),
  );

  final String title;
  final String place;
  final String? pumpId;
  final DateTime? since;
}

class Panel {
  const Panel({
    required this.siteName,
    required this.online,
    required this.updatedAt,
    required this.systems,
    required this.faults,
  });

  /// Throws a [FormatException] when a part that decides the overall status is
  /// missing, so that a broken answer can never read as "no active faults".
  factory Panel.fromJson(Json json) {
    final online = json['online'];
    if (online is! bool || json['systems'] is! List || json['faults'] is! List) {
      throw const FormatException('Incomplete panel status');
    }
    final systems = _list(json['systems'], PumpSystem.fromJson);
    final faults = _list(json['faults'], Fault.fromJson);
    final listed = {for (final fault in faults) fault.pumpId};
    return Panel(
      siteName: _text(json['siteName'], 'Fire panel'),
      online: online,
      updatedAt: _time(json['updatedAt']),
      systems: online ? systems : [for (final system in systems) system.withoutContact()],
      faults: [
        ...faults,
        // A tripped pump is a fault even if the server did not list it.
        for (final system in systems)
          for (final pump in system.pumps)
            if (pump.state == PumpState.tripped && !listed.contains(pump.id))
              Fault(title: '${pump.name} tripped', place: system.name, pumpId: pump.id),
      ],
    );
  }

  final String siteName;

  /// Whether the server is hearing from the fire panel.
  final bool online;

  /// When the fire panel last reported.
  final DateTime? updatedAt;
  final List<PumpSystem> systems;
  final List<Fault> faults;

  int count(PumpState state) =>
      systems.expand((system) => system.pumps).where((pump) => pump.state == state).length;

  int faultsIn(PumpSystem system) {
    final pumps = {for (final pump in system.pumps) pump.id};
    return faults
        .where((fault) => fault.place == system.name || pumps.contains(fault.pumpId))
        .length;
  }

  int get pumpCount => systems.fold(0, (total, system) => total + system.pumps.length);

  /// The same panel with every claim about the present withdrawn.
  Panel withoutContact() => Panel(
    siteName: siteName,
    online: online,
    updatedAt: updatedAt,
    systems: [for (final system in systems) system.withoutContact()],
    faults: faults,
  );
}

String _text(Object? value, [String fallback = '']) =>
    value is String && value.trim().isNotEmpty ? value.trim() : fallback;

DateTime? _time(Object? value) => value is String ? DateTime.tryParse(value)?.toLocal() : null;

List<T> _list<T>(Object? value, T Function(Json) convert) =>
    value is List ? [for (final item in value.whereType<Json>()) convert(item)] : <T>[];

T _enum<T extends Enum>(List<T> values, Object? raw, T fallback) {
  final name = raw is String ? raw.toLowerCase() : null;
  for (final value in values) {
    if (value.name == name) return value;
  }
  return fallback;
}
