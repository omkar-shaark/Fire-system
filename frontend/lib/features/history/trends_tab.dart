import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants/labels.dart';
import '../../core/theme/layout.dart';
import '../../core/theme/palette.dart';
import '../../shared/models/enums.dart';
import '../../shared/models/history.dart';
import '../../shared/widgets/date_range_filter.dart';
import '../../shared/widgets/page_body.dart';
import '../../shared/widgets/panel.dart';
import '../../shared/widgets/skeleton.dart';
import '../../shared/widgets/state_views.dart';
import '../auth/auth_controller.dart';
import '../dashboard/live_dashboard.dart';
import '../dashboard/pressure_panel.dart';
import 'trend_chart.dart';
import 'trends_provider.dart';

class TrendsTab extends ConsumerStatefulWidget {
  const TrendsTab({super.key});

  @override
  ConsumerState<TrendsTab> createState() => _TrendsTabState();
}

class _TrendsTabState extends ConsumerState<TrendsTab> {
  TrendPreset? _preset = TrendPreset.day;
  DateTimeRange? _range;

  /// Sensors switched off, so that newly configured ones start switched on.
  final _hidden = <String>{};

  Future<void> _pickRange(DateTime today) async {
    final range = await pickDateRange(context, today: today, current: _range);
    if (range == null || !mounted) return;
    setState(() {
      _range = range;
      _preset = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final live = ref.watch(liveDashboardProvider);
    final clock = ref.watch(siteClockProvider);
    final snapshot = live.snapshot;
    if (snapshot == null) {
      return live.error == null
          ? const LoadingView()
          : MessageView.error(
            message: live.error!,
            onRetry: ref.read(liveDashboardProvider.notifier).retryNow,
          );
    }
    final sensors =
        snapshot.allSensors.where((sensor) => sensor.metric == MetricType.pressure).toList();
    if (sensors.isEmpty) {
      return const MessageView(
        icon: Icons.speed,
        title: 'No pressure sensors are configured for this site',
      );
    }
    final styles = TrendStyle.forSensors(context, snapshot);
    // Load everything once; switching a line off needs no new request.
    final query = (
      preset: _preset,
      range: _range,
      sensorIds: sensors.map((sensor) => sensor.id).join(','),
    );
    final result = ref.watch(trendsProvider(query));

    return PageBody(
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final preset in TrendPreset.values)
              ChoiceChip(
                label: Text(preset.label),
                selected: _preset == preset,
                onSelected:
                    (_) => setState(() {
                      _preset = preset;
                      _range = null;
                    }),
              ),
            ChoiceChip(
              avatar: Icon(
                Icons.date_range_outlined,
                size: 18,
                color: context.palette.textSecondary,
              ),
              label: Text(_range == null ? 'Custom dates' : formatRange(_range!)),
              selected: _range != null,
              showCheckmark: false,
              onSelected: (_) => _pickRange(clock.toSite(DateTime.now())),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Panel(
          padding: const EdgeInsets.fromLTRB(16, 16, 20, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TrendLegend(
                sensors: sensors,
                styles: styles,
                hidden: _hidden,
                onToggle:
                    (id) =>
                        setState(() => _hidden.contains(id) ? _hidden.remove(id) : _hidden.add(id)),
              ),
              const SizedBox(height: 20),
              SizedBox(
                height: AppLayout.of(context).isCompact ? 300 : 400,
                child: switch (result) {
                  AsyncValue(hasValue: true, :final value?) => TrendPlot(
                    trends: value,
                    hidden: _hidden,
                    styles: styles,
                    clock: clock,
                  ),
                  AsyncValue(hasError: true, :final error) => MessageView.error(
                    message: '$error',
                    onRetry: () => ref.invalidate(trendsProvider(query)),
                  ),
                  _ => const SkeletonPulse(
                    label: 'Loading pressure history',
                    child: Bone(height: 300, radius: 10),
                  ),
                },
              ),
            ],
          ),
        ),
        if (result.value case final trends? when !trends.isEmpty) ...[
          const SizedBox(height: 16),
          Panel(padding: EdgeInsets.zero, child: _Summary(trends: trends, styles: styles)),
        ],
        const SizedBox(height: 12),
        Text(
          'Each point averages the valid readings in its interval. Gaps mean that no valid '
          'reading was received. Times are in ${ref.watch(currentSiteProvider)?.timezone}.',
          style: TextStyle(color: context.palette.textSecondary, fontSize: 13.5),
        ),
      ],
    );
  }
}

/// The chart in figures: the extremes of each measurement in the period.
class _Summary extends StatelessWidget {
  const _Summary({required this.trends, required this.styles});

  final Trends trends;
  final Map<String, TrendStyle> styles;

  @override
  Widget build(BuildContext context) {
    Widget cell(String text, {bool head = false, bool first = false}) => Padding(
      padding: EdgeInsets.fromLTRB(first ? 0 : 8, 12, 0, 12),
      child: Text(
        text,
        textAlign: first ? TextAlign.start : TextAlign.end,
        style: TextStyle(
          color: head ? context.palette.textSecondary : context.palette.text,
          fontSize: head ? 14 : 15,
          fontWeight: head || first ? FontWeight.w500 : FontWeight.w600,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
    );
    final rows = trends.series.where((series) => series.points.isNotEmpty).toList();
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 4),
      child: Table(
        columnWidths: const {0: FlexColumnWidth(2.2)},
        defaultVerticalAlignment: TableCellVerticalAlignment.middle,
        border: TableBorder(horizontalInside: BorderSide(color: context.palette.border)),
        children: [
          TableRow(
            children: [
              cell('Measurement', head: true, first: true),
              cell('Lowest', head: true),
              cell('Highest', head: true),
            ],
          ),
          for (final series in rows)
            TableRow(
              children: [
                Row(
                  children: [
                    if (styles[series.sensorId] case final style?) ...[
                      TrendKey(style: style),
                      const SizedBox(width: 10),
                    ],
                    Expanded(child: cell(series.name.replaceAll(' Pressure', ''), first: true)),
                  ],
                ),
                cell(
                  formatValue(
                    series.points.map((point) => point.min).reduce(math.min),
                    series.unit,
                  ),
                ),
                cell(
                  formatValue(
                    series.points.map((point) => point.max).reduce(math.max),
                    series.unit,
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }
}
