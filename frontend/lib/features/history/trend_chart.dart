import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../../core/constants/labels.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/motion.dart';
import '../../core/theme/palette.dart';
import '../../shared/models/dashboard.dart';
import '../../shared/models/enums.dart';
import '../../shared/models/history.dart';

/// Color plus dash pattern, so lines differ without relying on color.
class TrendStyle {
  const TrendStyle(this.color, this.dashed);

  /// The color is that of the system. Within a system the lines alternate,
  /// which makes the upper zone solid and the lower zone dashed.
  static Map<String, TrendStyle> forSensors(BuildContext context, Dashboard dashboard) => {
    for (final group in dashboard.groups)
      for (final (index, sensor)
          in group.sensors.where((sensor) => sensor.metric == MetricType.pressure).indexed)
        sensor.id: TrendStyle(context.palette.system(group.type), index.isOdd),
  };

  final Color color;
  final bool dashed;
}

/// The small line sample that serves as the legend.
class TrendKey extends StatelessWidget {
  const TrendKey({super.key, required this.style});

  final TrendStyle style;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 20,
    height: 12,
    child: Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        for (var i = 0; i < (style.dashed ? 3 : 1); i += 1)
          Container(width: style.dashed ? 5 : 20, height: 3, color: style.color),
      ],
    ),
  );
}

/// Names the lines. Each name switches its line off and on.
class TrendLegend extends StatelessWidget {
  const TrendLegend({
    super.key,
    required this.sensors,
    required this.styles,
    required this.hidden,
    required this.onToggle,
  });

  final List<Sensor> sensors;
  final Map<String, TrendStyle> styles;
  final Set<String> hidden;
  final ValueChanged<String> onToggle;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Wrap(
      spacing: 4,
      runSpacing: 2,
      children: [
        for (final sensor in sensors)
          if (styles[sensor.id] case final style?)
            Tooltip(
              message: hidden.contains(sensor.id) ? 'Show this line' : 'Hide this line',
              child: Semantics(
                button: true,
                toggled: !hidden.contains(sensor.id),
                child: InkWell(
                  onTap: () => onToggle(sensor.id),
                  borderRadius: BorderRadius.circular(6),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Opacity(
                          opacity: hidden.contains(sensor.id) ? 0.35 : 1,
                          child: TrendKey(style: style),
                        ),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            sensor.name.replaceAll(RegExp(' Zone Pressure| Pressure'), ''),
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                              color: hidden.contains(sensor.id) ? p.textSecondary : p.text,
                              decoration:
                                  hidden.contains(sensor.id) ? TextDecoration.lineThrough : null,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
      ],
    );
  }
}

class TrendChart extends StatelessWidget {
  const TrendChart({super.key, required this.trends, required this.styles, required this.clock});

  final Trends trends;
  final Map<String, TrendStyle> styles;
  final SiteClock clock;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final axis = TextStyle(color: p.textSecondary, fontSize: 12, fontFeatures: tabular);
    // Minutes since midnight at the site on the first day, so that the labels
    // fall on whole hours and days.
    final first = clock.toSite(trends.from);
    final origin = clock.startOfDay(first);
    double x(DateTime time) => time.difference(origin).inSeconds / 60;
    DateTime timeAt(double x) => origin.add(Duration(seconds: (x * 60).round()));

    final points = trends.series.expand((series) => series.points);
    final low = points.map((point) => point.average).reduce(math.min);
    final high = points.map((point) => point.average).reduce(math.max);
    final interval = niceInterval(math.max(high - low, 1) / 4);
    final minY = math.max(0.0, ((low / interval).floor() - 1) * interval);
    final maxY = ((high / interval).ceil() + 1) * interval;
    final minX = x(trends.from);
    final maxX = math.max(minX + 1, x(trends.to));
    final unit = trends.series.first.unit;
    final longRange = trends.to.difference(trends.from) > const Duration(hours: 48);

    // Day labels repeat with steps shorter than a day.
    final shortest = longRange ? 24 * 60.0 : 0.0;

    return LayoutBuilder(
      builder: (context, constraints) {
        final labels = math.max(2, (constraints.maxWidth / 95).floor());
        return LineChart(
          LineChartData(
            minX: minX,
            maxX: maxX,
            minY: minY,
            maxY: maxY,
            clipData: const FlClipData.all(),
            borderData: FlBorderData(show: false),
            gridData: FlGridData(
              drawVerticalLine: false,
              horizontalInterval: interval,
              getDrawingHorizontalLine:
                  (_) => FlLine(color: context.palette.border, strokeWidth: 1),
            ),
            titlesData: FlTitlesData(
              topTitles: const AxisTitles(),
              rightTitles: const AxisTitles(),
              leftTitles: AxisTitles(
                axisNameWidget: Text(unit, style: axis),
                axisNameSize: 22,
                sideTitles: SideTitles(
                  showTitles: true,
                  reservedSize: 40,
                  interval: interval,
                  getTitlesWidget:
                      (value, meta) => SideTitleWidget(
                        meta: meta,
                        child: Text(value.toStringAsFixed(interval < 1 ? 1 : 0), style: axis),
                      ),
                ),
              ),
              bottomTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  reservedSize: 30,
                  interval: timeInterval(math.max(shortest, (maxX - minX) / labels)),
                  minIncluded: false,
                  maxIncluded: false,
                  getTitlesWidget:
                      (value, meta) => SideTitleWidget(
                        meta: meta,
                        fitInside: SideTitleFitInsideData.fromTitleMeta(meta, distanceFromEdge: 0),
                        child: Text(
                          clock.format(timeAt(value), longRange ? 'd MMM' : 'HH:mm'),
                          style: axis,
                        ),
                      ),
                ),
              ),
            ),
            lineTouchData: LineTouchData(
              // A crosshair through every line at the same moment.
              getTouchedSpotIndicator:
                  (bar, indexes) => [
                    for (final _ in indexes)
                      TouchedSpotIndicatorData(
                        FlLine(
                          color: p.textSecondary.withValues(alpha: 0.7),
                          strokeWidth: 1,
                          dashArray: const [3, 3],
                        ),
                        FlDotData(
                          getDotPainter:
                              (_, _, bar, _) => FlDotCirclePainter(
                                radius: 4,
                                color: bar.color ?? p.accent,
                                strokeWidth: 2,
                                strokeColor: p.surface,
                              ),
                        ),
                      ),
                  ],
              getTouchLineEnd: (_, _) => double.infinity,
              touchTooltipData: LineTouchTooltipData(
                fitInsideHorizontally: true,
                fitInsideVertically: true,
                maxContentWidth: 260,
                getTooltipColor: (_) => context.palette.surfaceRaised,
                getTooltipItems:
                    (spots) => [
                      for (final (index, spot) in spots.indexed)
                        LineTooltipItem(
                          index == 0
                              ? '${clock.format(timeAt(spot.x), 'd MMM yyyy, HH:mm')}\n'
                              : '',
                          TextStyle(color: context.palette.textSecondary, fontSize: 13),
                          textAlign: TextAlign.left,
                          children: [
                            TextSpan(
                              text: '\u25CF ',
                              style: TextStyle(
                                color: styles[trends.series[spot.barIndex].sensorId]!.color,
                              ),
                            ),
                            TextSpan(
                              text:
                                  '${trends.series[spot.barIndex].name.replaceAll(' Pressure', '')}: '
                                  '${spot.y.toStringAsFixed(2)} $unit',
                              style: TextStyle(
                                color: context.palette.text,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                    ],
              ),
            ),
            lineBarsData: [for (final series in trends.series) _bar(series, x)],
          ),
          duration: Motion.of(context, Motion.settle),
        );
      },
    );
  }

  LineChartBarData _bar(TrendSeries series, double Function(DateTime) x) {
    final style = styles[series.sensorId]!;
    final spots = spotsWithGaps(series.points, trends.step, x);
    return LineChartBarData(
      spots: spots,
      color: style.color,
      barWidth: 2,
      isCurved: true,
      curveSmoothness: 0.22,
      preventCurveOverShooting: true,
      belowBarData: BarAreaData(
        show: true,
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            style.color.withValues(alpha: style.dashed ? 0.05 : 0.14),
            style.color.withValues(alpha: 0),
          ],
        ),
      ),
      dashArray: style.dashed ? [6, 4] : null,
      // A reading with a gap on both sides draws no line, so mark it.
      dotData: FlDotData(
        checkToShowDot: (spot, bar) => _isolated(bar.spots, spot),
        getDotPainter:
            (_, _, _, _) => FlDotCirclePainter(radius: 2.5, color: style.color, strokeWidth: 0),
      ),
    );
  }

  static bool _isolated(List<FlSpot> spots, FlSpot spot) {
    final index = spots.indexOf(spot);
    bool gapAt(int i) => i < 0 || i >= spots.length || spots[i].isNull();
    return gapAt(index - 1) && gapAt(index + 1);
  }
}

/// Inserts a break wherever at least one interval has no valid reading, so the
/// chart never draws a line through a period without data.
List<FlSpot> spotsWithGaps(List<TrendPoint> points, Duration step, double Function(DateTime) x) {
  final spots = <FlSpot>[];
  DateTime? previous;
  for (final point in points) {
    if (previous != null && point.time.difference(previous) > step * 1.5) {
      spots.add(FlSpot.nullSpot);
    }
    spots.add(FlSpot(x(point.time), point.average));
    previous = point.time;
  }
  return spots;
}

/// Minutes between time labels: the shortest familiar step at or above [rough].
double timeInterval(double rough) {
  const hour = 60.0;
  const day = 24 * hour;
  const steps = [5.0, 15.0, 30.0, hour, 2 * hour, 3 * hour, 6 * hour, 12 * hour, day, 2 * day];
  for (final step in steps) {
    if (step >= rough) return step;
  }
  return (rough / day).ceil() * day;
}

/// The nearest 1, 2 or 5 times a power of ten at or above [rough].
double niceInterval(double rough) {
  final power = math.pow(10, (math.log(rough) / math.ln10).floor()).toDouble();
  for (final factor in const [1, 2, 5]) {
    if (factor * power >= rough) return factor * power;
  }
  return 10 * power;
}
