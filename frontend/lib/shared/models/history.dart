import 'enums.dart';
import 'json.dart';

class PageOf<T> {
  const PageOf({
    required this.items,
    required this.page,
    required this.pageSize,
    required this.total,
  });

  factory PageOf.fromJson(Json json, T Function(Json) convert) => PageOf(
    items: readList(json['data'], convert),
    page: readInt(json['page'], 1),
    pageSize: readInt(json['pageSize'], 25),
    total: readInt(json['total']),
  );

  final List<T> items;
  final int page;
  final int pageSize;
  final int total;
}

class FaultRecord {
  const FaultRecord({
    required this.id,
    required this.type,
    required this.status,
    required this.critical,
    required this.affected,
    required this.equipmentId,
    required this.groupName,
    required this.groupType,
    required this.occurredAt,
    required this.clearedAt,
    required this.lastReportedAt,
    required this.quality,
  });

  factory FaultRecord.fromJson(Json json) {
    final group = json['group'] as Json?;
    return FaultRecord(
      id: json['id'] as String,
      type: readEnum(FaultType.values, json['faultType'], FaultType.other),
      status: readEnum(FaultStatus.values, json['status'], FaultStatus.active),
      critical: json['severity'] != 'WARNING',
      affected: json['affected'] as String? ?? '',
      equipmentId: json['equipmentId'] as String?,
      groupName: group?['name'] as String?,
      groupType: readEnum(GroupType.values, group?['type'], GroupType.other),
      occurredAt: readTime(json['occurredAt']),
      clearedAt: readTime(json['clearedAt']),
      lastReportedAt: readTime(json['lastReportedAt']),
      quality: readEnum(DataQuality.values, json['dataQuality'], DataQuality.unknown),
    );
  }

  final String id;
  final FaultType type;
  final FaultStatus status;
  final bool critical;
  final String affected;
  final String? equipmentId;
  final String? groupName;
  final GroupType groupType;
  final DateTime? occurredAt;
  final DateTime? clearedAt;
  final DateTime? lastReportedAt;
  final DataQuality quality;
}

class EventRecord {
  const EventRecord({
    required this.id,
    required this.type,
    required this.faultType,
    required this.previousValue,
    required this.currentValue,
    required this.late,
    required this.source,
    required this.occurredAt,
  });

  factory EventRecord.fromJson(Json json) => EventRecord(
    id: json['id'] as String,
    type: readEnum(EventType.values, json['eventType'], EventType.other),
    faultType: json['faultType'] == null
        ? null
        : readEnum(FaultType.values, json['faultType'], FaultType.other),
    previousValue: json['previousValue'] as String?,
    currentValue: json['currentValue'] as String?,
    late: json['late'] == true,
    source: json['source'] as String? ?? '',
    occurredAt: readTime(json['occurredAt']),
  );

  final String id;
  final EventType type;
  final FaultType? faultType;
  final String? previousValue;
  final String? currentValue;

  /// Arrived after newer data had already been applied.
  final bool late;
  final String source;
  final DateTime? occurredAt;
}

class TrendPoint {
  const TrendPoint({
    required this.time,
    required this.average,
    required this.min,
    required this.max,
  });

  final DateTime time;
  final double average;
  final double min;
  final double max;
}

class TrendSeries {
  const TrendSeries({
    required this.sensorId,
    required this.name,
    required this.unit,
    required this.points,
  });

  factory TrendSeries.fromJson(Json json) {
    final points = <TrendPoint>[];
    for (final point in readList(json['points'], (item) => item)) {
      final time = readTime(point['t']);
      final average = readNumber(point['avg']);
      if (time == null || average == null) continue;
      points.add(
        TrendPoint(
          time: time,
          average: average,
          min: readNumber(point['min']) ?? average,
          max: readNumber(point['max']) ?? average,
        ),
      );
    }
    return TrendSeries(
      sensorId: json['sensorId'] as String,
      name: json['displayName'] as String? ?? '',
      unit: json['unit'] as String? ?? '',
      points: points,
    );
  }

  final String sensorId;
  final String name;
  final String unit;
  final List<TrendPoint> points;
}

class Trends {
  const Trends({
    required this.from,
    required this.to,
    required this.step,
    required this.series,
  });

  factory Trends.fromJson(Json json) => Trends(
    from: readTime(json['from']) ?? DateTime.now().toUtc(),
    to: readTime(json['to']) ?? DateTime.now().toUtc(),
    step: Duration(seconds: readInt(json['stepSeconds'], 60)),
    series: readList(json['series'], TrendSeries.fromJson),
  );

  final DateTime from;
  final DateTime to;
  final Duration step;
  final List<TrendSeries> series;

  bool get isEmpty => series.every((entry) => entry.points.isEmpty);
}
